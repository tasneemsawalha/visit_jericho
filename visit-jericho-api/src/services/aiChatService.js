const { createChatCompletion, isConfigured } = require('./sambanovaService');
const {
  buildSystemPrompt,
  loadJerichoContext,
  loadDestinationInfo,
  getSuggestions,
  normalizeLocale,
} = require('./chatContextService');

function deriveSessionTitle(message) {
  const text = String(message || '').trim().replace(/\s+/g, ' ');
  if (!text) return 'New chat';
  return text.length > 48 ? `${text.slice(0, 48)}…` : text;
}

async function listSessions(supabaseAdmin, profileId, limit = 20) {
  const { data, error } = await supabaseAdmin
    .from('ai_chat_sessions')
    .select('id,title,role_context,locale,created_at,updated_at')
    .eq('profile_id', profileId)
    .order('updated_at', { ascending: false })
    .limit(limit);

  if (error) throw error;
  return data || [];
}

async function getSessionMessages(supabaseAdmin, profileId, sessionId) {
  const session = await getOwnedSession(supabaseAdmin, profileId, sessionId);
  if (!session) {
    const err = new Error('session not found');
    err.status = 404;
    throw err;
  }

  const { data, error } = await supabaseAdmin
    .from('ai_chat_messages')
    .select('id,role,content,created_at')
    .eq('session_id', sessionId)
    .neq('role', 'system')
    .order('created_at', { ascending: true });

  if (error) throw error;
  return { session, messages: data || [] };
}

async function getOwnedSession(supabaseAdmin, profileId, sessionId) {
  const { data } = await supabaseAdmin
    .from('ai_chat_sessions')
    .select('id,title,role_context,locale,created_at,updated_at')
    .eq('id', sessionId)
    .eq('profile_id', profileId)
    .maybeSingle();
  return data;
}

async function deleteSession(supabaseAdmin, profileId, sessionId) {
  const session = await getOwnedSession(supabaseAdmin, profileId, sessionId);
  if (!session) {
    const err = new Error('session not found');
    err.status = 404;
    throw err;
  }
  const { error } = await supabaseAdmin.from('ai_chat_sessions').delete().eq('id', sessionId);
  if (error) throw error;
  return { ok: true };
}

async function createSession(supabaseAdmin, profileId, { role, locale, title }) {
  const { data, error } = await supabaseAdmin
    .from('ai_chat_sessions')
    .insert({
      profile_id: profileId,
      title: title || 'New chat',
      role_context: role || 'visitor',
      locale: normalizeLocale(locale),
    })
    .select('id,title,role_context,locale,created_at,updated_at')
    .single();

  if (error) throw error;
  return data;
}

async function sendMessage(supabaseAdmin, profile, payload) {
  const message = String(payload.message || '').trim();
  if (!message) {
    const err = new Error('message is required');
    err.status = 400;
    throw err;
  }
  if (message.length > 4000) {
    const err = new Error('message is too long');
    err.status = 400;
    throw err;
  }

  if (!isConfigured()) {
    const err = new Error('AI assistant is not configured on the server');
    err.status = 503;
    throw err;
  }

  const locale = normalizeLocale(payload.locale);
  const role = profile.role || payload.role || 'visitor';
  let session = null;

  if (payload.sessionId) {
    session = await getOwnedSession(supabaseAdmin, profile.id, payload.sessionId);
    if (!session) {
      const err = new Error('session not found');
      err.status = 404;
      throw err;
    }
  } else {
    session = await createSession(supabaseAdmin, profile.id, {
      role,
      locale,
      title: deriveSessionTitle(message),
    });
  }

  const destinationSlug =
  profile.destination_slug ||
  'jericho-palestine';

const [
  jerichoContext,
  destination,
] = await Promise.all([
  loadJerichoContext(
    supabaseAdmin,
    destinationSlug
  ),

  loadDestinationInfo(
    supabaseAdmin,
    destinationSlug
  ),
]);

const systemPrompt = buildSystemPrompt({
  role,
  locale,
  jerichoContext,
  profile,
  destination,
});

  const { data: history } = await supabaseAdmin
    .from('ai_chat_messages')
    .select('role,content')
    .eq('session_id', session.id)
    .neq('role', 'system')
    .order('created_at', { ascending: true })
    .limit(20);

  const llmMessages = [
    { role: 'system', content: systemPrompt },
    ...(history || []).map((row) => ({ role: row.role, content: row.content })),
    { role: 'user', content: message },
  ];

  await supabaseAdmin.from('ai_chat_messages').insert({
    session_id: session.id,
    role: 'user',
    content: message,
  });

  const completion = await createChatCompletion(llmMessages);

  await supabaseAdmin.from('ai_chat_messages').insert({
    session_id: session.id,
    role: 'assistant',
    content: completion.content,
  });

  const title = session.title === 'New chat' ? deriveSessionTitle(message) : session.title;
  await supabaseAdmin
    .from('ai_chat_sessions')
    .update({
      title,
      updated_at: new Date().toISOString(),
      role_context: role,
      locale,
    })
    .eq('id', session.id);

  return {
    sessionId: session.id,
    title,
    reply: completion.content,
    model: completion.model,
    suggestions: getSuggestions(
  role,
  locale,
  destination.nameEn,
  destination.nameAr
),
  };
}

module.exports = {
  listSessions,
  getSessionMessages,
  deleteSession,
  sendMessage,
  getSuggestions,
  getOwnedSession,
  createSession,
  deriveSessionTitle,
};
