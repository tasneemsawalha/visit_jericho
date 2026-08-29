function cleanText(value, max = 2000) {
  return String(value ?? '').trim().slice(0, max);
}

function roleOf(profile) {
  return String(profile?.role || '').toLowerCase();
}

function isAdmin(profile) {
  return roleOf(profile) === 'admin';
}

function isSupportUser(profile) {
  return ['visitor', 'student', 'family'].includes(roleOf(profile));
}

async function getConversationForProfile(db, conversationId, profile) {
  let query = db
    .from('support_chat_conversations')
    .select('*')
    .eq('id', conversationId);

  if (!isAdmin(profile)) {
    query = query.eq('user_profile_id', profile.id);
  }

  const { data, error } = await query.maybeSingle();
  if (error) throw error;
  return data || null;
}

async function startSupportConversation(db, profile) {
  if (!isSupportUser(profile)) {
    return { error: 'Only visitor, student, or family accounts can contact support.' };
  }

  const { data: existing, error: existingError } = await db
    .from('support_chat_conversations')
    .select('*')
    .eq('user_profile_id', profile.id)
    .eq('status', 'open')
    .order('updated_at', { ascending: false })
    .limit(1)
    .maybeSingle();

  if (existingError) throw existingError;
  if (existing) return { conversation: existing };

  const now = new Date().toISOString();
  const { data, error } = await db
    .from('support_chat_conversations')
    .insert({
      user_profile_id: profile.id,
      status: 'open',
      created_at: now,
      updated_at: now,
    })
    .select('*')
    .single();

  if (error) {
    if (String(error.code) === '23505') {
      const { data: duplicate, error: duplicateError } = await db
        .from('support_chat_conversations')
        .select('*')
        .eq('user_profile_id', profile.id)
        .eq('status', 'open')
        .single();
      if (duplicateError) throw duplicateError;
      return { conversation: duplicate };
    }
    throw error;
  }

  return { conversation: data };
}

async function listSupportConversations(db, profile) {
  let query = db
    .from('support_chat_conversations')
    .select('*')
    .order('updated_at', { ascending: false });

  if (!isAdmin(profile)) {
    if (!isSupportUser(profile)) return [];
    query = query.eq('user_profile_id', profile.id);
  }

  const { data: rows, error } = await query;
  if (error) throw error;

  const conversations = rows || [];
  if (!conversations.length) return [];

  const userIds = [...new Set(conversations.map((c) => c.user_profile_id).filter(Boolean))];
  const { data: users, error: usersError } = await db
    .from('profiles')
    .select('id,full_name,email,avatar_url,role,city,country,destination_slug')
    .in('id', userIds);
  if (usersError) throw usersError;
  const userMap = new Map((users || []).map((u) => [u.id, u]));

  const conversationIds = conversations.map((c) => c.id);
  const { data: messages, error: messagesError } = await db
    .from('support_chat_messages')
    .select('id,conversation_id,sender_profile_id,message,created_at,read_at')
    .in('conversation_id', conversationIds)
    .order('created_at', { ascending: false });
  if (messagesError) throw messagesError;

  const lastByConversation = new Map();
  const unreadByConversation = new Map();
  for (const msg of messages || []) {
    if (!lastByConversation.has(msg.conversation_id)) {
      lastByConversation.set(msg.conversation_id, msg);
    }

    const incoming = isAdmin(profile)
      ? msg.sender_profile_id !== profile.id && userIds.includes(msg.sender_profile_id)
      : msg.sender_profile_id !== profile.id;

    if (incoming && !msg.read_at) {
      unreadByConversation.set(
        msg.conversation_id,
        (unreadByConversation.get(msg.conversation_id) || 0) + 1
      );
    }
  }

  return conversations.map((conversation) => ({
    ...conversation,
    user_profile: userMap.get(conversation.user_profile_id) || null,
    other_profile: isAdmin(profile)
      ? (userMap.get(conversation.user_profile_id) || null)
      : {
          id: 'support-team',
          full_name: 'Visit Jericho Support',
          avatar_url: null,
          role: 'admin',
        },
    last_message: lastByConversation.get(conversation.id) || null,
    unread_count: unreadByConversation.get(conversation.id) || 0,
  }));
}

async function listSupportMessages(db, conversationId, profile) {
  const conversation = await getConversationForProfile(db, conversationId, profile);
  if (!conversation) return { error: 'Support conversation not found.' };

  const { data, error } = await db
    .from('support_chat_messages')
    .select('id,conversation_id,sender_profile_id,message,created_at,read_at')
    .eq('conversation_id', conversationId)
    .order('created_at', { ascending: true });
  if (error) throw error;

  await db
    .from('support_chat_messages')
    .update({ read_at: new Date().toISOString() })
    .eq('conversation_id', conversationId)
    .neq('sender_profile_id', profile.id)
    .is('read_at', null);

  return {
    conversation,
    messages: data || [],
    current_profile_id: profile.id,
  };
}

async function sendSupportMessage(db, conversationId, profile, body = {}) {
  const conversation = await getConversationForProfile(db, conversationId, profile);
  if (!conversation) return { error: 'Support conversation not found.' };

  const message = cleanText(body.message || body.text, 2000);
  if (!message) return { error: 'Message cannot be empty.' };

  const now = new Date().toISOString();
  const { data, error } = await db
    .from('support_chat_messages')
    .insert({
      conversation_id: conversationId,
      sender_profile_id: profile.id,
      message,
      created_at: now,
    })
    .select('id,conversation_id,sender_profile_id,message,created_at,read_at')
    .single();
  if (error) throw error;

  const { error: updateError } = await db
    .from('support_chat_conversations')
    .update({ updated_at: now })
    .eq('id', conversationId);
  if (updateError) throw updateError;

  return { message: data };
}

async function markSupportConversationRead(db, conversationId, profile) {
  const conversation = await getConversationForProfile(db, conversationId, profile);
  if (!conversation) return { error: 'Support conversation not found.' };

  const { error } = await db
    .from('support_chat_messages')
    .update({ read_at: new Date().toISOString() })
    .eq('conversation_id', conversationId)
    .neq('sender_profile_id', profile.id)
    .is('read_at', null);
  if (error) throw error;
  return { ok: true };
}

module.exports = {
  startSupportConversation,
  listSupportConversations,
  listSupportMessages,
  sendSupportMessage,
  markSupportConversationRead,
};
