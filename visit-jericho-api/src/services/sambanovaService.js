const fetch = (...args) => import('node-fetch').then(({ default: f }) => f(...args));
const OpenAI = require('openai');

const OPENAI_API_KEY = process.env.OPENAI_API_KEY || '';
const OPENAI_TEXT_MODEL =
  process.env.OPENAI_TEXT_MODEL || 'gpt-5-mini';

const openai = OPENAI_API_KEY
  ? new OpenAI({
      apiKey: OPENAI_API_KEY,
    })
  : null;
const SAMBANOVA_API_KEY = process.env.SAMBANOVA_API_KEY || '';
const SAMBANOVA_BASE_URL = (process.env.SAMBANOVA_BASE_URL || 'https://api.sambanova.ai/v1').replace(
  /\/$/,
  ''
);

const SAMBANOVA_MODEL = process.env.SAMBANOVA_MODEL || 'DeepSeek-V3.1';

// Optional comma-separated fallbacks in .env.
// Example:
// SAMBANOVA_FALLBACK_MODELS=Meta-Llama-3.3-70B-Instruct,gpt-oss-120b,MiniMax-M2.7
const DEFAULT_FALLBACK_MODELS = [
  'Meta-Llama-3.3-70B-Instruct',
  'gpt-oss-120b',
  'MiniMax-M2.7',
];

const SAMBANOVA_FALLBACK_MODELS = (
  process.env.SAMBANOVA_FALLBACK_MODELS
    ? process.env.SAMBANOVA_FALLBACK_MODELS.split(',')
    : DEFAULT_FALLBACK_MODELS
)
  .map((model) => model.trim())
  .filter(Boolean);

const SAMBANOVA_MAX_TOKENS = Number(process.env.SAMBANOVA_MAX_TOKENS) || 1536;
const SAMBANOVA_TEMPERATURE = Number(process.env.SAMBANOVA_TEMPERATURE) || 0.4;

function isConfigured() {
  return Boolean(
    SAMBANOVA_API_KEY ||
    OPENAI_API_KEY
  );
}

function uniqueModels(models) {
  return [...new Set(models.filter(Boolean))];
}

function extractErrorMessage(data, status) {
  return (
    data?.error?.message ||
    data?.message ||
    `SambaNova error (${status})`
  );
}

function shouldTryFallback(status, message) {
  const text = String(message || '').toLowerCase();

  // Temporary provider/capacity/rate-limit failures.
  if ([408, 425, 429, 500, 502, 503, 504].includes(status)) {
    return true;
  }

  // Some provider errors are returned with a generic 4xx status.
  if (
    text.includes('high demand') ||
    text.includes('busy') ||
    text.includes('overload') ||
    text.includes('capacity') ||
    text.includes('temporarily unavailable') ||
    text.includes('try again later') ||
    text.includes('rate limit') ||
    text.includes('timeout')
  ) {
    return true;
  }

  // If a configured model becomes unavailable/renamed, allow another model.
  if (
    (status === 400 || status === 404) &&
    (text.includes('model') || text.includes('not found') || text.includes('unavailable'))
  ) {
    return true;
  }

  return false;
}

async function requestModel(model, messages, options = {}) {
  const response = await fetch(`${SAMBANOVA_BASE_URL}/chat/completions`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${SAMBANOVA_API_KEY}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      model,
      messages,
      temperature: options.temperature ?? SAMBANOVA_TEMPERATURE,
      max_tokens: options.maxTokens ?? SAMBANOVA_MAX_TOKENS,
      stream: false,
    }),
  });

  const data = await response.json().catch(() => ({}));

  if (!response.ok) {
    const message = extractErrorMessage(data, response.status);
    const err = new Error(message);
    err.providerStatus = response.status;
    err.status = response.status >= 500 ? 502 : response.status === 429 ? 503 : 400;
    err.details = data;
    err.model = model;
    throw err;
  }

  const content = data?.choices?.[0]?.message?.content;

  if (!content) {
    const err = new Error(`Empty response from SambaNova model ${model}`);
    err.status = 502;
    err.providerStatus = 502;
    err.model = model;
    throw err;
  }

  return {
    content: String(content).trim(),
    model: data?.model || model,
    usage: data?.usage || null,
  };
}
async function requestOpenAI(
  messages,
  options = {},
) {
  if (!openai) {
    const err = new Error(
      'OpenAI fallback is not configured',
    );
    err.status = 503;
    throw err;
  }

  const model = OPENAI_TEXT_MODEL;

  try {
  const response =
  await openai.responses.create({
    model,
    input: messages,

    // OpenAI needs a little more output room,
    // especially for Plan Mode.
    max_output_tokens: Math.max(
      options.maxTokens ?? SAMBANOVA_MAX_TOKENS,
      1536,
    ),
  });

    const content = response?.output_text;

    if (!content) {
      const err = new Error(
        `Empty response from OpenAI model ${model}`,
      );

      err.status = 502;
      err.providerStatus = 502;
      err.model = model;
      throw err;
    }

    return {
      content: String(content).trim(),
      model: response?.model || model,
      usage: response?.usage || null,
    };
  } catch (error) {
    const providerStatus =
      Number(error?.status) || 500;

    console.warn(
      `[OpenAI] Fallback model "${model}" failed (${providerStatus}): ${error?.message || error}`,
    );

    const err = new Error(
      error?.message ||
        'OpenAI fallback failed',
    );

    err.status =
      providerStatus === 429
        ? 503
        : providerStatus >= 500
          ? 502
          : 500;

    err.providerStatus = providerStatus;
    err.model = model;
    err.cause = error;

    throw err;
  }
}
async function createChatCompletion(
  messages,
  options = {},
) {
  if (!isConfigured()) {
    const err = new Error(
      'AI assistant is not configured on the server',
    );
    err.status = 503;
    throw err;
  }

  const primaryModel =
    options.model || SAMBANOVA_MODEL;

  const fallbackModels =
    Array.isArray(options.fallbackModels)
      ? options.fallbackModels
      : SAMBANOVA_FALLBACK_MODELS;

  const modelsToTry =
    SAMBANOVA_API_KEY
      ? uniqueModels([
          primaryModel,
          ...fallbackModels,
        ])
      : [];

  let lastError = null;

  for (
    let i = 0;
    i < modelsToTry.length;
    i += 1
  ) {
    const model = modelsToTry[i];

    try {
      const result = await requestModel(
        model,
        messages,
        options,
      );

      if (i > 0) {
        console.warn(
          `[SambaNova] Primary model failed; fallback succeeded with "${result.model}".`,
        );
      }

      return result;
    } catch (error) {
      lastError = error;

      const providerStatus =
        error.providerStatus ||
        error.status ||
        500;

      console.warn(
        `[SambaNova] Model "${model}" failed (${providerStatus}): ${error.message}`,
      );

      const retryable =
        shouldTryFallback(
          providerStatus,
          error.message,
        );

      // عند Rate Limit ننتقل فورًا إلى OpenAI
      // بدل تجربة كل موديلات SambaNova.
      if (
        providerStatus === 429 &&
        OPENAI_API_KEY
      ) {
        break;
      }

      const canTryAnotherSamba =
        i < modelsToTry.length - 1 &&
        retryable;

      if (!canTryAnotherSamba) {
        if (
          OPENAI_API_KEY &&
          retryable
        ) {
          break;
        }

        throw error;
      }
    }
  }

  // OpenAI fallback
  if (OPENAI_API_KEY) {
    try {
      console.warn(
        '[AI] SambaNova unavailable; trying OpenAI fallback.',
      );

      return await requestOpenAI(
        messages,
        options,
      );
    } catch (openAiError) {
      lastError = openAiError;
    }
  }

  const err = new Error(
    'AI service is temporarily busy. Please try again in a moment.',
  );

  err.status = 503;
  err.cause = lastError;

  throw err;
}
function getPublicConfig() {
  return {
    enabled: isConfigured(),
    provider: 'SambaNova',
    model: SAMBANOVA_MODEL,
    fallbackModels: SAMBANOVA_FALLBACK_MODELS,
  };
}

module.exports = {
  createChatCompletion,
  isConfigured,
  getPublicConfig,
  SAMBANOVA_MODEL,
  SAMBANOVA_FALLBACK_MODELS,
};
