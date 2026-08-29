/*
 * Quiz Analytics Service
 *
 * هذا الملف للقراءة والحساب فقط.
 * لا يعدّل المحاولات أو النقاط أو الشارات.
 */

function roundNumber(
  value,
  digits = 2
) {
  const number = Number(value);

  if (!Number.isFinite(number)) {
    return 0;
  }

  const factor =
    10 ** digits;

  return Math.round(
    number * factor
  ) / factor;
}

/*
 * جلب جميع الصفوف حتى لو تجاوزت
 * نتيجة Supabase الحد الافتراضي.
 */
async function fetchAllRows(
  queryFactory,
  pageSize = 1000
) {
  const rows = [];
  let from = 0;

  while (true) {
    const to =
      from + pageSize - 1;

    const {
      data,
      error,
    } = await queryFactory()
      .range(from, to);

    if (error) {
      throw error;
    }

    const page =
      data || [];

    rows.push(...page);

    if (
      page.length < pageSize
    ) {
      break;
    }

    from += pageSize;
  }

  return rows;
}

function createDailyBuckets(
  days = 7
) {
  const buckets = {};
  const now = new Date();

  for (
    let i = days - 1;
    i >= 0;
    i--
  ) {
    const date =
      new Date(now);

    date.setDate(
      date.getDate() - i
    );

    const key =
      date
        .toISOString()
        .slice(0, 10);

    buckets[key] = {
      date: key,
      attempts: 0,
      correct: 0,
      incorrect: 0,
    };
  }

  return buckets;
}

async function getQuizAnalytics(
  supabaseAdmin,
  {
    days = 7,
    limit = 6,
    destinationSlug = '',
  } = {}
) {
  /*
   * نجلب البيانات بدون تعديلها.
   */
  const [
    attempts,
    questions,
    quizzes,
    landmarks,
    students,
  ] = await Promise.all([
    fetchAllRows(
      () =>
        supabaseAdmin
          .from('quiz_attempts')
          .select(
            [
              'id',
              'profile_id',
              'question_id',
              'is_correct',
              'points_earned',
              'attempted_at',
            ].join(',')
          )
          .order(
            'id',
            {
              ascending: true,
            }
          )
    ),

    fetchAllRows(
      () =>
        supabaseAdmin
          .from('quiz_questions')
          .select(
            [
              'id',
              'quiz_id',
              'points',
              'is_active',
              'destination_slug',
            ].join(',')
          )
          .order(
            'id',
            {
              ascending: true,
            }
          )
    ),

    fetchAllRows(
      () =>
        supabaseAdmin
          .from('landmark_quizzes')
          .select(
            [
              'id',
              'landmark_id',
              'is_active',
            ].join(',')
          )
          .order(
            'id',
            {
              ascending: true,
            }
          )
    ),

    fetchAllRows(
      () =>
        supabaseAdmin
     .from('landmarks')
.select(
  [
    'id',
    'slug',
    'title_en',
    'title_ar',
    'is_active',
    'destination_slug',
  ].join(',')
)
          .order(
            'id',
            {
              ascending: true,
            }
          )
    ),

    fetchAllRows(
      () =>
        supabaseAdmin
          .from('profiles')
          .select(
            'id,role'
          )
          .eq(
            'role',
            'student'
          )
          .order(
            'id',
            {
              ascending: true,
            }
          )
    ),
  ]);

  /*
   * عند اختيار مدينة، نسمح فقط بمعالم هذه المدينة.
   * ثم تُفلتر الاختبارات والأسئلة والمحاولات تلقائيًا
   * من خلال علاقاتها بهذه المعالم.
   */
  const normalizedDestinationSlug =
    String(destinationSlug || '').trim();

  const destinationLandmarks =
    normalizedDestinationSlug
      ? landmarks.filter(
          (landmark) =>
            landmark.destination_slug ===
            normalizedDestinationSlug
        )
      : landmarks;

  const destinationLandmarkIds =
    new Set(
      destinationLandmarks.map(
        (landmark) => landmark.id
      )
    );

  /*
   * نستخدم الاختبارات والأسئلة
   * الفعالة فقط، مثل منطق المشروع الحالي.
   */
  const activeQuizById =
    new Map(
      quizzes
        .filter(
          (quiz) =>
            quiz.is_active !== false &&
            (
              !normalizedDestinationSlug ||
              destinationLandmarkIds.has(
                quiz.landmark_id
              )
            )
        )
        .map(
          (quiz) => [
            quiz.id,
            quiz,
          ]
        )
    );

  const activeQuestionById =
    new Map();

  const questionIdsByQuiz =
    new Map();

  for (const question of questions) {
    if (
      question.is_active === false ||
      !activeQuizById.has(
        question.quiz_id
      )
    ) {
      continue;
    }

    activeQuestionById.set(
      question.id,
      question
    );

    if (
      !questionIdsByQuiz.has(
        question.quiz_id
      )
    ) {
      questionIdsByQuiz.set(
        question.quiz_id,
        new Set()
      );
    }

    questionIdsByQuiz
      .get(question.quiz_id)
      .add(question.id);
  }

  const landmarkById =
    new Map(
      destinationLandmarks.map(
        (landmark) => [
          landmark.id,
          landmark,
        ]
      )
    );

  const studentIds =
    new Set(
      students.map(
        (student) =>
          student.id
      )
    );

  /*
   * نستبعد أي محاولة:
   * - ليست لطالب.
   * - لسؤال غير فعال.
   * - لا ترتبط باختبار فعال.
   */
  const validAttempts =
    attempts.filter(
      (attempt) =>
        studentIds.has(
          attempt.profile_id
        ) &&
        activeQuestionById.has(
          attempt.question_id
        )
    );

  /*
   * ملخص عام.
   */
  const totalAttempts =
    validAttempts.length;

  const correctAttempts =
    validAttempts.filter(
      (attempt) =>
        attempt.is_correct === true
    ).length;

  const incorrectAttempts =
    totalAttempts -
    correctAttempts;

  const uniqueStudents =
    new Set(
      validAttempts.map(
        (attempt) =>
          attempt.profile_id
      )
    ).size;

  let totalPossiblePoints = 0;
  let totalEarnedPoints = 0;

  for (const attempt of validAttempts) {
    const question =
      activeQuestionById.get(
        attempt.question_id
      );

    totalPossiblePoints +=
      Number(
        question?.points
      ) || 0;

    totalEarnedPoints +=
      Number(
        attempt.points_earned
      ) || 0;
  }

  const correctAnswerRate =
    totalAttempts > 0
      ? roundNumber(
          (
            correctAttempts /
            totalAttempts
          ) *
            100,
          1
        )
      : 0;

  const averageScorePercentage =
    totalPossiblePoints > 0
      ? roundNumber(
          (
            totalEarnedPoints /
            totalPossiblePoints
          ) *
            100,
          1
        )
      : 0;

  /*
   * تجميع الأسئلة التي أجابها
   * كل طالب داخل كل Quiz.
   */
  const answersByStudentQuiz =
    new Map();

  for (const attempt of validAttempts) {
    const question =
      activeQuestionById.get(
        attempt.question_id
      );

    if (!question) {
      continue;
    }

    const quizId =
      question.quiz_id;

    const key =
      `${attempt.profile_id}::${quizId}`;

    if (
      !answersByStudentQuiz.has(
        key
      )
    ) {
      answersByStudentQuiz.set(
        key,
        {
          profileId:
            attempt.profile_id,

          quizId,

          questionIds:
            new Set(),
        }
      );
    }

    answersByStudentQuiz
      .get(key)
      .questionIds
      .add(
        attempt.question_id
      );
  }

  const completedEntries = [];

  for (
    const entry of
      answersByStudentQuiz.values()
  ) {
    const requiredQuestionIds =
      questionIdsByQuiz.get(
        entry.quizId
      );

    if (
      !requiredQuestionIds ||
      requiredQuestionIds.size === 0
    ) {
      continue;
    }

    const completed =
      entry.questionIds.size ===
        requiredQuestionIds.size &&
      [
        ...requiredQuestionIds,
      ].every(
        (questionId) =>
          entry.questionIds.has(
            questionId
          )
      );

    if (completed) {
      completedEntries.push(
        entry
      );
    }
  }

  /*
   * النشاط اليومي لآخر 7 أيام.
   */
  const dailyBuckets =
    createDailyBuckets(days);

  for (const attempt of validAttempts) {
    if (!attempt.attempted_at) {
      continue;
    }

    const key =
      String(
        attempt.attempted_at
      ).slice(0, 10);

    if (!dailyBuckets[key]) {
      continue;
    }

    dailyBuckets[key].attempts +=
      1;

    if (
      attempt.is_correct === true
    ) {
      dailyBuckets[key].correct +=
        1;
    } else {
      dailyBuckets[key].incorrect +=
        1;
    }
  }

  /*
   * أداء كل معلم.
   */
  const performanceMap =
    new Map();

  for (const attempt of validAttempts) {
    const question =
      activeQuestionById.get(
        attempt.question_id
      );

    const quiz =
      activeQuizById.get(
        question?.quiz_id
      );

    const landmarkId =
      quiz?.landmark_id;

    if (!landmarkId) {
      continue;
    }

    if (
      !performanceMap.has(
        landmarkId
      )
    ) {
      performanceMap.set(
        landmarkId,
        {
          landmarkId,
          attempts: 0,
          correct: 0,
          incorrect: 0,
          earnedPoints: 0,
          possiblePoints: 0,
          participants:
            new Set(),
          completedQuizzes: 0,
        }
      );
    }

    const entry =
      performanceMap.get(
        landmarkId
      );

    entry.attempts += 1;

    if (
      attempt.is_correct === true
    ) {
      entry.correct += 1;
    } else {
      entry.incorrect += 1;
    }

    entry.earnedPoints +=
      Number(
        attempt.points_earned
      ) || 0;

    entry.possiblePoints +=
      Number(
        question?.points
      ) || 0;

    entry.participants.add(
      attempt.profile_id
    );
  }

  /*
   * إضافة عدد مرات إكمال Quiz
   * لكل معلم.
   */
  for (
    const completed of
      completedEntries
  ) {
    const quiz =
      activeQuizById.get(
        completed.quizId
      );

    const landmarkId =
      quiz?.landmark_id;

    if (
      landmarkId &&
      performanceMap.has(
        landmarkId
      )
    ) {
      performanceMap.get(
        landmarkId
      ).completedQuizzes += 1;
    }
  }

  const performanceByLandmark =
    [
      ...performanceMap.values(),
    ]
      .map((entry) => {
        const landmark =
          landmarkById.get(
            entry.landmarkId
          );

        const averageScore =
          entry.possiblePoints > 0
            ? roundNumber(
                (
                  entry.earnedPoints /
                  entry.possiblePoints
                ) *
                  100,
                1
              )
            : 0;

        const accuracy =
          entry.attempts > 0
            ? roundNumber(
                (
                  entry.correct /
                  entry.attempts
                ) *
                  100,
                1
              )
            : 0;

        return {
          landmarkId:
            entry.landmarkId,

          label:
            landmark?.title_en ||
            landmark?.title_ar ||
            landmark?.slug ||
            'Landmark',

          attempts:
            entry.attempts,

          correct:
            entry.correct,

          incorrect:
            entry.incorrect,

          averageScorePercentage:
            averageScore,

          correctAnswerRate:
            accuracy,

          uniqueParticipants:
            entry.participants.size,

          completedQuizzes:
            entry.completedQuizzes,
        };
      })
      .sort((a, b) => {
        if (
          b.averageScorePercentage !==
          a.averageScorePercentage
        ) {
          return (
            b.averageScorePercentage -
            a.averageScorePercentage
          );
        }

        return (
          b.attempts -
          a.attempts
        );
      });

  /*
   * أصعب الاختبارات:
   * الأقل في نسبة الإجابات الصحيحة.
   */
  const hardestQuizzes =
    [...performanceByLandmark]
      .filter(
        (item) =>
          item.attempts > 0
      )
      .sort((a, b) => {
        if (
          a.correctAnswerRate !==
          b.correctAnswerRate
        ) {
          return (
            a.correctAnswerRate -
            b.correctAnswerRate
          );
        }

        return (
          b.attempts -
          a.attempts
        );
      })
      .slice(0, limit);

  return {
    overview: {
      questionAttempts:
        totalAttempts,

      correctAttempts,
      incorrectAttempts,

      uniqueStudents,

      correctAnswerRate,

      averageScorePercentage,

      completedQuizzes:
        completedEntries.length,
    },

    activityDaily:
      Object.values(
        dailyBuckets
      ),

    performanceByLandmark,

    hardestQuizzes,
  };
}

module.exports = {
  getQuizAnalytics,
};