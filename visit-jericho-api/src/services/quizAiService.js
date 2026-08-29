const OpenAI = require('openai');

const openai = new OpenAI({
  apiKey: process.env.OPENAI_API_KEY,
});

function buildQuizPrompt({
  landmarkNameEn,
  landmarkNameAr,
  descriptionEn,
  descriptionAr,
  category,
  questionCount,
}) {
  return `
Generate exactly ${questionCount} educational multiple-choice questions
about the following landmark in its destination city.

Landmark name in English:
${landmarkNameEn}

Landmark name in Arabic:
${landmarkNameAr || landmarkNameEn}

English description:
${descriptionEn || 'No English description provided.'}

Arabic description:
${descriptionAr || 'لا يوجد وصف عربي.'}

Category:
${category || 'General'}

Rules:
- Use only the information provided above.
- Do not invent dates, names, events, or historical facts.
- Each question must contain exactly four options.
- Only one option must be correct.
- Distribute correct answers across A, B, C, and D; do not make all answers the same letter.
- Write every question and option in both English and Arabic.
- Make incorrect options plausible but clearly incorrect.
- Avoid repeating the same fact.
- Add a short explanation for the correct answer.
`.trim();
}


function swapOptionValues(question, first, second) {
  const suffixes = ['En', 'Ar'];

  for (const suffix of suffixes) {
    const firstKey = `option${first.toUpperCase()}${suffix}`;
    const secondKey = `option${second.toUpperCase()}${suffix}`;

    const temp = question[firstKey];
    question[firstKey] = question[secondKey];
    question[secondKey] = temp;
  }
}

function balanceCorrectOptions(questions) {
  const targetOrder = ['a', 'b', 'c', 'd'];

  return questions.map((rawQuestion, index) => {
    const question = { ...rawQuestion };
    const currentCorrect = String(
      question.correctOption || ''
    ).toLowerCase();

    const targetCorrect =
      targetOrder[index % targetOrder.length];

    if (
      ['a', 'b', 'c', 'd'].includes(currentCorrect) &&
      currentCorrect !== targetCorrect
    ) {
      swapOptionValues(
        question,
        currentCorrect,
        targetCorrect
      );
    }

    question.correctOption = targetCorrect;
    return question;
  });
}

async function generateQuizQuestions({
  landmarkNameEn,
  landmarkNameAr,
  descriptionEn,
  descriptionAr,
  category,
  questionCount = 5,
}) {
  if (!process.env.OPENAI_API_KEY) {
    throw new Error(
      'OPENAI_API_KEY is missing from the backend .env file.'
    );
  }

  const safeCount = Math.min(
    Math.max(Number(questionCount) || 5, 1),
    10
  );

  const response = await openai.responses.create({
    model:
      process.env.OPENAI_TEXT_MODEL ||
      'gpt-5-mini',

    input: [
      {
        role: 'system',
        content:
          'You create accurate bilingual educational quizzes for the multi-city tourism application.',
      },
      {
        role: 'user',
        content: buildQuizPrompt({
          landmarkNameEn,
          landmarkNameAr,
          descriptionEn,
          descriptionAr,
          category,
          questionCount: safeCount,
        }),
      },
    ],

    text: {
      format: {
        type: 'json_schema',
        name: 'landmark_quiz',
        strict: true,

        schema: {
          type: 'object',
          additionalProperties: false,

          properties: {
            questions: {
              type: 'array',
              minItems: safeCount,
              maxItems: safeCount,

              items: {
                type: 'object',
                additionalProperties: false,

                properties: {
                  questionEn: {
                    type: 'string',
                  },

                  questionAr: {
                    type: 'string',
                  },

                  optionAEn: {
                    type: 'string',
                  },

                  optionBEn: {
                    type: 'string',
                  },

                  optionCEn: {
                    type: 'string',
                  },

                  optionDEn: {
                    type: 'string',
                  },

                  optionAAr: {
                    type: 'string',
                  },

                  optionBAr: {
                    type: 'string',
                  },

                  optionCAr: {
                    type: 'string',
                  },

                  optionDAr: {
                    type: 'string',
                  },

                  correctOption: {
                    type: 'string',
                    enum: ['a', 'b', 'c', 'd'],
                  },

                  explanationEn: {
                    type: 'string',
                  },

                  explanationAr: {
                    type: 'string',
                  },
                },

                required: [
                  'questionEn',
                  'questionAr',
                  'optionAEn',
                  'optionBEn',
                  'optionCEn',
                  'optionDEn',
                  'optionAAr',
                  'optionBAr',
                  'optionCAr',
                  'optionDAr',
                  'correctOption',
                  'explanationEn',
                  'explanationAr',
                ],
              },
            },
          },

          required: [
            'questions',
          ],
        },
      },
    },
  });

  if (!response.output_text) {
    throw new Error(
      'OpenAI did not return quiz questions.'
    );
  }

  const parsed =
    JSON.parse(response.output_text);

  if (
    !Array.isArray(parsed.questions) ||
    parsed.questions.length !== safeCount
  ) {
    throw new Error(
      'OpenAI returned an invalid number of questions.'
    );
  }

  return balanceCorrectOptions(parsed.questions);
}
async function saveAiGeneratedQuestions(
  supabaseAdmin,
  quizId,
  questions
) {
  if (!quizId) {
    throw new Error('quizId is required');
  }

  if (!Array.isArray(questions) || questions.length === 0) {
    throw new Error('No generated questions to save');
  }

  const { count, error: countError } = await supabaseAdmin
    .from('quiz_questions')
    .select('id', {
      count: 'exact',
      head: true,
    })
    .eq('quiz_id', quizId);

  if (countError) {
    throw countError;
  }

  const startingOrder = count || 0;

  const rows = questions.map((question, index) => ({
    quiz_id: quizId,

    question_en: question.questionEn,
    question_ar: question.questionAr,

    option_a_en: question.optionAEn,
    option_b_en: question.optionBEn,
    option_c_en: question.optionCEn,
    option_d_en: question.optionDEn,

    option_a_ar: question.optionAAr,
    option_b_ar: question.optionBAr,
    option_c_ar: question.optionCAr,
    option_d_ar: question.optionDAr,

    correct_option: question.correctOption,

    explanation_en: question.explanationEn,
    explanation_ar: question.explanationAr,

    points: 10,
    sort_order: startingOrder + index + 1,
    is_active: true,

    updated_at: new Date().toISOString(),
  }));

  const { data, error } = await supabaseAdmin
    .from('quiz_questions')
    .insert(rows)
    .select('*');

  if (error) {
    throw error;
  }

  return data || [];
}
module.exports = {
  generateQuizQuestions,
  saveAiGeneratedQuestions,
};