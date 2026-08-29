function cleanText(value, max = 2000) {
  return String(value ?? '').trim().slice(0, max);
}

async function getConversationForUser(db, conversationId, profileId) {
  const { data, error } = await db
    .from('guide_chat_conversations')
    .select('*')
    .eq('id', conversationId)
    .or(`visitor_profile_id.eq.${profileId},guide_profile_id.eq.${profileId}`)
    .maybeSingle();
  if (error) throw error;
  return data || null;
}

async function startConversation(db, visitorProfile, body = {}) {
  const guideId = cleanText(body.guide_id || body.guideId, 100);
  const guideProfileIdInput = cleanText(
    body.guide_profile_id || body.guideProfileId,
    100
  );

  let guideProfileId = guideProfileIdInput;
  let guideProfileRow = null;

  if (guideId) {
    const { data, error } = await db
      .from('guide_profiles')
      .select('id,profile_id,is_approved')
      .eq('id', guideId)
      .maybeSingle();
    if (error) throw error;
    guideProfileRow = data || null;
    guideProfileId = data?.profile_id || '';
  } else if (guideProfileId) {
    const { data, error } = await db
      .from('guide_profiles')
      .select('id,profile_id,is_approved')
      .eq('profile_id', guideProfileId)
      .maybeSingle();
    if (error) throw error;
    guideProfileRow = data || null;
  }

  if (!guideProfileRow || !guideProfileId) {
    return { error: 'Guide not found.' };
  }
  if (guideProfileRow.is_approved !== true) {
    return { error: 'Guide is not approved.' };
  }

  if (visitorProfile.id === guideProfileId) {
    return { error: 'You cannot message yourself.' };
  }

  const visitorRole = String(visitorProfile.role || '').toLowerCase();
  if (!['visitor', 'student', 'family'].includes(visitorRole)) {
    return { error: 'Only visitor accounts can start a guide conversation.' };
  }

  const visitorDestination = String(visitorProfile.destination_slug || '');
  const { data: guidePublic, error: guidePublicError } = await db
    .from('profiles')
    .select('id,full_name,avatar_url,destination_slug,role')
    .eq('id', guideProfileId)
    .maybeSingle();
  if (guidePublicError) throw guidePublicError;
  if (!guidePublic || String(guidePublic.role).toLowerCase() !== 'guide') {
    return { error: 'Guide profile is unavailable.' };
  }

  if (
    visitorDestination &&
    guidePublic.destination_slug &&
    visitorDestination !== guidePublic.destination_slug
  ) {
    return { error: 'This guide belongs to another destination.' };
  }

  const { data: existing, error: existingError } = await db
    .from('guide_chat_conversations')
    .select('*')
    .eq('visitor_profile_id', visitorProfile.id)
    .eq('guide_profile_id', guideProfileId)
    .maybeSingle();
  if (existingError) throw existingError;

  if (existing) {
    return { conversation: existing };
  }

  const now = new Date().toISOString();
  const { data, error } = await db
    .from('guide_chat_conversations')
    .insert({
      visitor_profile_id: visitorProfile.id,
      guide_profile_id: guideProfileId,
      created_at: now,
      updated_at: now,
    })
    .select('*')
    .single();

  if (error) {
    // A concurrent request may have created the same pair.
    if (String(error.code) === '23505') {
      const { data: duplicate, error: duplicateError } = await db
        .from('guide_chat_conversations')
        .select('*')
        .eq('visitor_profile_id', visitorProfile.id)
        .eq('guide_profile_id', guideProfileId)
        .single();
      if (duplicateError) throw duplicateError;
      return { conversation: duplicate };
    }
    throw error;
  }

  return { conversation: data };
}

async function listConversations(db, profile) {
  const profileId = profile.id;
  const { data: rows, error } = await db
    .from('guide_chat_conversations')
    .select('*')
    .or(`visitor_profile_id.eq.${profileId},guide_profile_id.eq.${profileId}`)
    .order('updated_at', { ascending: false });
  if (error) throw error;

  const conversations = rows || [];
  if (!conversations.length) return [];

  const participantIds = new Set();
  for (const c of conversations) {
    participantIds.add(c.visitor_profile_id);
    participantIds.add(c.guide_profile_id);
  }

  const { data: profiles, error: profileError } = await db
    .from('profiles')
    .select('id,full_name,avatar_url,role,city,country,destination_slug')
    .in('id', [...participantIds]);
  if (profileError) throw profileError;
  const profileMap = new Map((profiles || []).map((p) => [p.id, p]));

  const ids = conversations.map((c) => c.id);
  const { data: messages, error: messagesError } = await db
    .from('guide_chat_messages')
    .select('id,conversation_id,sender_profile_id,message,created_at,read_at')
    .in('conversation_id', ids)
    .order('created_at', { ascending: false });
  if (messagesError) throw messagesError;

  const lastByConversation = new Map();
  const unreadByConversation = new Map();
  for (const msg of messages || []) {
    if (!lastByConversation.has(msg.conversation_id)) {
      lastByConversation.set(msg.conversation_id, msg);
    }
    if (msg.sender_profile_id !== profileId && !msg.read_at) {
      unreadByConversation.set(
        msg.conversation_id,
        (unreadByConversation.get(msg.conversation_id) || 0) + 1
      );
    }
  }

  return conversations.map((c) => {
    const otherId =
      c.visitor_profile_id === profileId
        ? c.guide_profile_id
        : c.visitor_profile_id;
    return {
      ...c,
      other_profile: profileMap.get(otherId) || null,
      last_message: lastByConversation.get(c.id) || null,
      unread_count: unreadByConversation.get(c.id) || 0,
    };
  });
}

async function listMessages(db, conversationId, profileId) {
  const conversation = await getConversationForUser(
    db,
    conversationId,
    profileId
  );
  if (!conversation) return { error: 'Conversation not found.' };

  const { data, error } = await db
    .from('guide_chat_messages')
    .select('id,conversation_id,sender_profile_id,message,created_at,read_at')
    .eq('conversation_id', conversationId)
    .order('created_at', { ascending: true });
  if (error) throw error;

  await db
    .from('guide_chat_messages')
    .update({ read_at: new Date().toISOString() })
    .eq('conversation_id', conversationId)
    .neq('sender_profile_id', profileId)
    .is('read_at', null);

  return { conversation, messages: data || [] };
}

async function sendMessage(db, conversationId, profileId, body = {}) {
  const conversation = await getConversationForUser(
    db,
    conversationId,
    profileId
  );
  if (!conversation) return { error: 'Conversation not found.' };

  const message = cleanText(body.message || body.text, 2000);
  if (!message) return { error: 'Message cannot be empty.' };

  const now = new Date().toISOString();
  const { data, error } = await db
    .from('guide_chat_messages')
    .insert({
      conversation_id: conversationId,
      sender_profile_id: profileId,
      message,
      created_at: now,
    })
    .select('id,conversation_id,sender_profile_id,message,created_at,read_at')
    .single();
  if (error) throw error;

  const { error: updateError } = await db
    .from('guide_chat_conversations')
    .update({ updated_at: now })
    .eq('id', conversationId);
  if (updateError) throw updateError;

  return { message: data };
}

async function markConversationRead(db, conversationId, profileId) {
  const conversation = await getConversationForUser(
    db,
    conversationId,
    profileId
  );
  if (!conversation) return { error: 'Conversation not found.' };

  const { error } = await db
    .from('guide_chat_messages')
    .update({ read_at: new Date().toISOString() })
    .eq('conversation_id', conversationId)
    .neq('sender_profile_id', profileId)
    .is('read_at', null);
  if (error) throw error;
  return { ok: true };
}

module.exports = {
  startConversation,
  listConversations,
  listMessages,
  sendMessage,
  markConversationRead,
};
