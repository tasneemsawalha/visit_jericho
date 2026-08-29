const BADGE_DEFS = {
  first_quiz: {
    id: 'first_quiz',
    labelEn: 'First Quiz',
    labelAr: 'أول اختبار',
    icon: 'school',
  },
  quiz_explorer: {
    id: 'quiz_explorer',
    labelEn: 'Quiz Explorer',
    labelAr: 'مستكشف المعالم',
    icon: 'explore',
  },
  point_collector: {
    id: 'point_collector',
    labelEn: 'Point Collector',
    labelAr: 'جامع النقاط',
    icon: 'stars',
  },
  scholar: {
    id: 'scholar',
    labelEn: 'Destination Scholar',
    labelAr: 'باحث أريحا',
    icon: 'menu_book',
  },
  jericho_master: {
    id: 'jericho_master',
    labelEn: 'Destination Master',
    labelAr: 'خبير أريحا',
    icon: 'emoji_events',
  },
};

const LANDMARK_COMPLETION_BONUS = 15;

function nowIso() {
  return new Date().toISOString();
}

function normalizeOption(value) {
  const opt = String(value || '').toLowerCase().trim();
  return ['a', 'b', 'c', 'd'].includes(opt) ? opt : null;
}

function mapQuestionForStudent(row, attempt) {
  return {
    id: row.id,
    questionEn: row.question_en,
    questionAr: row.question_ar || '',
    options: {
      a: { en: row.option_a_en, ar: row.option_a_ar || '' },
      b: { en: row.option_b_en, ar: row.option_b_ar || '' },
      c: { en: row.option_c_en, ar: row.option_c_ar || '' },
      d: { en: row.option_d_en, ar: row.option_d_ar || '' },
    },
    points: row.points,
    sortOrder: row.sort_order,
    attempted: Boolean(attempt),
    previousAnswer: attempt
      ? {
          selectedOption: attempt.selected_option,
          isCorrect: attempt.is_correct,
          pointsEarned: attempt.points_earned,
          explanationEn: row.explanation_en || '',
          explanationAr: row.explanation_ar || '',
        }
      : null,
  };
}

function mapQuestionForAdmin(row) {
  return {
    id: row.id,
    quizId: row.quiz_id,
    questionEn: row.question_en,
    questionAr: row.question_ar || '',
    optionAEn: row.option_a_en,
    optionBEn: row.option_b_en,
    optionCEn: row.option_c_en,
    optionDEn: row.option_d_en,
    optionAAr: row.option_a_ar || '',
    optionBAr: row.option_b_ar || '',
    optionCAr: row.option_c_ar || '',
    optionDAr: row.option_d_ar || '',
    correctOption: row.correct_option,
    explanationEn: row.explanation_en || '',
    explanationAr: row.explanation_ar || '',
    points: row.points,
    sortOrder: row.sort_order,
    isActive: row.is_active !== false,
  };
}

async function getLandmarkBySlug(supabaseAdmin, slug) {
  const { data, error } = await supabaseAdmin
    .from('landmarks')
    .select('id,slug,title_en,title_ar')
    .eq('slug', slug)
    .maybeSingle();
  if (error) throw error;
  return data;
}

async function getQuizForLandmarkSlug(supabaseAdmin, profileId, slug) {
  const landmark = await getLandmarkBySlug(supabaseAdmin, slug);
  if (!landmark) return { error: 'Landmark not found' };

  const { data: quiz, error: quizErr } = await supabaseAdmin
    .from('landmark_quizzes')
    .select('*')
    .eq('landmark_id', landmark.id)
    .eq('is_active', true)
    .maybeSingle();
  if (quizErr) throw quizErr;
  if (!quiz) return { quiz: null, landmark, questions: [] };

  const { data: questions, error: qErr } = await supabaseAdmin
    .from('quiz_questions')
    .select('*')
    .eq('quiz_id', quiz.id)
    .eq('is_active', true)
    .order('sort_order', { ascending: true });
  if (qErr) throw qErr;

  const questionIds = (questions || []).map((q) => q.id);
  let attempts = [];
  if (profileId && questionIds.length > 0) {
    const { data: attemptRows, error: aErr } = await supabaseAdmin
      .from('quiz_attempts')
      .select('*')
      .eq('profile_id', profileId)
      .in('question_id', questionIds);
    if (aErr) throw aErr;
    attempts = attemptRows || [];
  }

  const attemptByQuestion = new Map(attempts.map((a) => [a.question_id, a]));
  const mappedQuestions = (questions || []).map((q) =>
    mapQuestionForStudent(q, attemptByQuestion.get(q.id))
  );

  const answered = mappedQuestions.filter((q) => q.attempted).length;
  const correct = mappedQuestions.filter((q) => q.previousAnswer?.isCorrect).length;
  const totalPointsEarned = attempts.reduce((sum, a) => sum + (a.points_earned || 0), 0);

  return {
    landmark,
    quiz: {
      id: quiz.id,
      titleEn: quiz.title_en,
      titleAr: quiz.title_ar,
      landmarkId: landmark.id,
      landmarkSlug: landmark.slug,
      landmarkTitleEn: landmark.title_en,
      landmarkTitleAr: landmark.title_ar,
    },
    questions: mappedQuestions,
    progress: {
      total: mappedQuestions.length,
      answered,
      correct,
      completed: mappedQuestions.length > 0 && answered === mappedQuestions.length,
      pointsEarnedHere: totalPointsEarned,
    },
  };
}

async function countCompletedLandmarks(supabaseAdmin, profileId) {
  const { data: quizzes, error: qErr } = await supabaseAdmin
    .from('landmark_quizzes')
    .select('id,landmark_id')
    .eq('is_active', true);
  if (qErr) throw qErr;

  let completed = 0;
  for (const quiz of quizzes || []) {
    const { data: questions, error: qsErr } = await supabaseAdmin
      .from('quiz_questions')
      .select('id')
      .eq('quiz_id', quiz.id)
      .eq('is_active', true);
    if (qsErr) throw qsErr;
    const qIds = (questions || []).map((q) => q.id);
    if (qIds.length === 0) continue;

    const { data: attempts, error: aErr } = await supabaseAdmin
      .from('quiz_attempts')
      .select('question_id')
      .eq('profile_id', profileId)
      .in('question_id', qIds);
    if (aErr) throw aErr;
    if ((attempts || []).length === qIds.length) completed += 1;
  }
  return completed;
}

async function recalculateBadges(supabaseAdmin, profileId) {
  const { data: profile, error: pErr } = await supabaseAdmin
    .from('profiles')
    .select('student_points,student_badges,role')
    .eq('id', profileId)
    .maybeSingle();
  if (pErr) throw pErr;
  if (!profile || profile.role !== 'student') return [];

  const completedLandmarks = await countCompletedLandmarks(supabaseAdmin, profileId);
  const points = profile.student_points || 0;

  const badges = [];
  if (completedLandmarks >= 1) badges.push(BADGE_DEFS.first_quiz);
  if (completedLandmarks >= 3) badges.push(BADGE_DEFS.quiz_explorer);
  if (points >= 50) badges.push(BADGE_DEFS.point_collector);
  if (points >= 150) badges.push(BADGE_DEFS.scholar);
  if (points >= 300) badges.push(BADGE_DEFS.jericho_master);

  await supabaseAdmin
    .from('profiles')
    .update({ student_badges: badges })
    .eq('id', profileId);

  return badges;
}

async function submitQuizAnswer(supabaseAdmin, profileId, { questionId, selectedOption }) {
  const option = normalizeOption(selectedOption);
  if (!option) return { error: 'Invalid answer option' };

  const { data: question, error: qErr } = await supabaseAdmin
    .from('quiz_questions')
    .select('*, landmark_quizzes(id,landmark_id,is_active)')
    .eq('id', questionId)
    .maybeSingle();
  if (qErr) throw qErr;
  if (!question || !question.is_active || !question.landmark_quizzes?.is_active) {
    return { error: 'Question not found' };
  }

  const { data: existing } = await supabaseAdmin
    .from('quiz_attempts')
    .select('*')
    .eq('profile_id', profileId)
    .eq('question_id', questionId)
    .maybeSingle();
  if (existing) {
    return {
      alreadyAttempted: true,
      isCorrect: existing.is_correct,
      pointsEarned: existing.points_earned,
      explanationEn: question.explanation_en || '',
      explanationAr: question.explanation_ar || '',
      correctOption: question.correct_option,
    };
  }

  const isCorrect = option === question.correct_option;
  const pointsEarned = isCorrect ? (question.points || 10) : 0;

  const { error: insErr } = await supabaseAdmin.from('quiz_attempts').insert({
    profile_id: profileId,
    question_id: questionId,
    selected_option: option,
    is_correct: isCorrect,
    points_earned: pointsEarned,
  });
  if (insErr) throw insErr;

  let bonusEarned = 0;
  if (isCorrect) {
    const { data: profile } = await supabaseAdmin
      .from('profiles')
      .select('student_points')
      .eq('id', profileId)
      .maybeSingle();

    await supabaseAdmin
      .from('profiles')
      .update({ student_points: (profile?.student_points || 0) + pointsEarned })
      .eq('id', profileId);

    const { data: allQuestions } = await supabaseAdmin
      .from('quiz_questions')
      .select('id')
      .eq('quiz_id', question.quiz_id)
      .eq('is_active', true);
    const qIds = (allQuestions || []).map((q) => q.id);

    const { data: allAttempts } = await supabaseAdmin
      .from('quiz_attempts')
      .select('question_id,is_correct')
      .eq('profile_id', profileId)
      .in('question_id', qIds);

    const allAnswered = qIds.length > 0 && (allAttempts || []).length === qIds.length;
    const allCorrect = allAnswered && (allAttempts || []).every((a) => a.is_correct);

    if (allCorrect) {
      bonusEarned = LANDMARK_COMPLETION_BONUS;
      const { data: profileAfter } = await supabaseAdmin
        .from('profiles')
        .select('student_points')
        .eq('id', profileId)
        .maybeSingle();
      await supabaseAdmin
        .from('profiles')
        .update({ student_points: (profileAfter?.student_points || 0) + bonusEarned })
        .eq('id', profileId);
    }
  }

  const badges = await recalculateBadges(supabaseAdmin, profileId);
  const stats = await getStudentStats(supabaseAdmin, profileId);

  return {
    isCorrect,
    pointsEarned,
    bonusEarned,
    explanationEn: question.explanation_en || '',
    explanationAr: question.explanation_ar || '',
    correctOption: question.correct_option,
    stats,
    badges,
  };
}

async function getStudentRank(supabaseAdmin, profileId, points) {
  const { count, error } = await supabaseAdmin
    .from('profiles')
    .select('id', { count: 'exact', head: true })
    .eq('role', 'student')
    .gt('student_points', points);
  if (error) throw error;
  return (count || 0) + 1;
}

async function getStudentStats(supabaseAdmin, profileId) {
  const { data: profile, error } = await supabaseAdmin
    .from('profiles')
    .select('id,full_name,student_points,student_badges,role')
    .eq('id', profileId)
    .maybeSingle();
  if (error) throw error;
  if (!profile || profile.role !== 'student') return null;

  const rank = await getStudentRank(supabaseAdmin, profileId, profile.student_points || 0);

  const { data: attempts, error: aErr } = await supabaseAdmin
    .from('quiz_attempts')
    .select('question_id,is_correct,points_earned,attempted_at')
    .eq('profile_id', profileId)
    .order('attempted_at', { ascending: false });
  if (aErr) throw aErr;

  const progress = [];
  if ((attempts || []).length > 0) {
    const questionIds = [...new Set((attempts || []).map((a) => a.question_id))];
    const { data: questions, error: qErr } = await supabaseAdmin
      .from('quiz_questions')
      .select('id,quiz_id, landmark_quizzes(landmark_id, landmarks(slug,title_en,title_ar))')
      .in('id', questionIds);
    if (qErr) throw qErr;

    const landmarkMap = new Map();
    for (const question of questions || []) {
      const landmark = question.landmark_quizzes?.landmarks;
      const landmarkId = question.landmark_quizzes?.landmark_id;
      if (!landmarkId || !landmark) continue;
      if (!landmarkMap.has(landmarkId)) {
        landmarkMap.set(landmarkId, {
          landmarkId,
          slug: landmark.slug,
          titleEn: landmark.title_en,
          titleAr: landmark.title_ar,
          answered: 0,
          correct: 0,
          points: 0,
        });
      }
    }
    for (const attempt of attempts || []) {
      const question = (questions || []).find((q) => q.id === attempt.question_id);
      const landmarkId = question?.landmark_quizzes?.landmark_id;
      if (!landmarkId || !landmarkMap.has(landmarkId)) continue;
      const entry = landmarkMap.get(landmarkId);
      entry.answered += 1;
      if (attempt.is_correct) entry.correct += 1;
      entry.points += attempt.points_earned || 0;
    }
    progress.push(...landmarkMap.values());
  }

  return {
  profileId: profile.id,
  name: profile.full_name || 'Student',
  totalPoints: profile.student_points || 0,
  rank,
  badges: profile.student_badges || [],
  landmarksAttempted: progress.length,
  progress,
  totalAttempts: (attempts || []).length,
  correctAttempts: (attempts || []).filter((a) => a.is_correct).length,
};
}

async function getLeaderboard(supabaseAdmin, { limit = 20 } = {}) {
  const { data, error } = await supabaseAdmin
    .from('profiles')
    .select('id,full_name,student_points,student_badges')
    .eq('role', 'student')
    .order('student_points', { ascending: false })
    .limit(Math.min(limit, 50));
  if (error) throw error;

  return (data || []).map((row, index) => ({
    rank: index + 1,
    profileId: row.id,
    name: row.full_name || 'Student',
    points: row.student_points || 0,
    badges: row.student_badges || [],
  }));
}

async function listQuizzesForAdmin(supabaseAdmin, { destinationSlug } = {}) {
  let landmarksQuery = supabaseAdmin
    .from('landmarks')
    .select('id,slug,title_en,title_ar,is_active,destination_slug')
    .order('title_en');

  if (destinationSlug) {
    landmarksQuery = landmarksQuery.eq('destination_slug', destinationSlug);
  }

  const { data: landmarks, error: lErr } = await landmarksQuery;
  if (lErr) throw lErr;

  const { data: quizzes, error: qErr } = await supabaseAdmin
    .from('landmark_quizzes')
    .select('*, quiz_questions(id,is_active)');
  if (qErr) throw qErr;

  const quizByLandmark = new Map((quizzes || []).map((q) => [q.landmark_id, q]));

  return (landmarks || []).map((landmark) => {
    const quiz = quizByLandmark.get(landmark.id);
    const activeQuestions = (quiz?.quiz_questions || []).filter((q) => q.is_active !== false);
    return {
      landmarkId: landmark.id,
      landmarkSlug: landmark.slug,
      landmarkTitleEn: landmark.title_en,
      landmarkTitleAr: landmark.title_ar,
      landmarkActive: landmark.is_active !== false,
      quizId: quiz?.id || null,
      quizActive: quiz?.is_active !== false,
      questionCount: activeQuestions.length,
      titleEn: quiz?.title_en || '',
      titleAr: quiz?.title_ar || '',
    };
  });
}

async function getQuizAdminDetail(supabaseAdmin, landmarkSlug) {
  const landmark = await getLandmarkBySlug(supabaseAdmin, landmarkSlug);
  if (!landmark) return { error: 'Landmark not found' };

  const { data: quiz, error } = await supabaseAdmin
    .from('landmark_quizzes')
    .select('*')
    .eq('landmark_id', landmark.id)
    .maybeSingle();
  if (error) throw error;

  if (!quiz) {
    return { landmark, quiz: null, questions: [] };
  }

  const { data: questions, error: qErr } = await supabaseAdmin
    .from('quiz_questions')
    .select('*')
    .eq('quiz_id', quiz.id)
    .order('sort_order', { ascending: true });
  if (qErr) throw qErr;

  return {
    landmark,
    quiz: {
      id: quiz.id,
      titleEn: quiz.title_en,
      titleAr: quiz.title_ar,
      isActive: quiz.is_active !== false,
    },
    questions: (questions || []).map(mapQuestionForAdmin),
  };
}

async function upsertQuizForLandmark(supabaseAdmin, landmarkSlug, body = {}) {
  const landmark = await getLandmarkBySlug(supabaseAdmin, landmarkSlug);
  if (!landmark) return { error: 'Landmark not found' };

  const payload = {
    landmark_id: landmark.id,
    title_en: String(body.title_en ?? body.titleEn ?? 'Quick Quiz').trim() || 'Quick Quiz',
    title_ar: String(body.title_ar ?? body.titleAr ?? 'اختبار سريع').trim() || 'اختبار سريع',
    is_active: body.is_active !== false && body.isActive !== false,
    updated_at: nowIso(),
  };

  const { data: existing } = await supabaseAdmin
    .from('landmark_quizzes')
    .select('id')
    .eq('landmark_id', landmark.id)
    .maybeSingle();

  let quiz;
  if (existing) {
    const { data, error } = await supabaseAdmin
      .from('landmark_quizzes')
      .update(payload)
      .eq('id', existing.id)
      .select('*')
      .single();
    if (error) throw error;
    quiz = data;
  } else {
    const { data, error } = await supabaseAdmin
      .from('landmark_quizzes')
      .insert(payload)
      .select('*')
      .single();
    if (error) throw error;
    quiz = data;
  }

  return { quiz: { id: quiz.id, titleEn: quiz.title_en, titleAr: quiz.title_ar, isActive: quiz.is_active } };
}

async function createQuestion(supabaseAdmin, quizId, body = {}) {
  const correct = normalizeOption(body.correct_option ?? body.correctOption);
  if (!correct) return { error: 'correct_option must be a, b, c, or d' };
  if (!String(body.question_en ?? body.questionEn ?? '').trim()) {
    return { error: 'question_en is required' };
  }

  const row = {
    quiz_id: quizId,
    question_en: String(body.question_en ?? body.questionEn).trim(),
    question_ar: String(body.question_ar ?? body.questionAr ?? '').trim(),
    option_a_en: String(body.option_a_en ?? body.optionAEn ?? '').trim(),
    option_b_en: String(body.option_b_en ?? body.optionBEn ?? '').trim(),
    option_c_en: String(body.option_c_en ?? body.optionCEn ?? '').trim(),
    option_d_en: String(body.option_d_en ?? body.optionDEn ?? '').trim(),
    option_a_ar: String(body.option_a_ar ?? body.optionAAr ?? '').trim(),
    option_b_ar: String(body.option_b_ar ?? body.optionBAr ?? '').trim(),
    option_c_ar: String(body.option_c_ar ?? body.optionCAr ?? '').trim(),
    option_d_ar: String(body.option_d_ar ?? body.optionDAr ?? '').trim(),
    correct_option: correct,
    explanation_en: String(body.explanation_en ?? body.explanationEn ?? '').trim(),
    explanation_ar: String(body.explanation_ar ?? body.explanationAr ?? '').trim(),
    points: Number(body.points) > 0 ? Number(body.points) : 10,
    sort_order: Number.isFinite(Number(body.sort_order ?? body.sortOrder))
      ? Number(body.sort_order ?? body.sortOrder)
      : 0,
    is_active: body.is_active !== false && body.isActive !== false,
    updated_at: nowIso(),
  };

  const { data, error } = await supabaseAdmin
    .from('quiz_questions')
    .insert(row)
    .select('*')
    .single();
  if (error) throw error;
  return { question: mapQuestionForAdmin(data) };
}

async function updateQuestion(supabaseAdmin, questionId, body = {}) {
  const patch = { updated_at: nowIso() };
  const fields = [
    ['question_en', 'questionEn'],
    ['question_ar', 'questionAr'],
    ['option_a_en', 'optionAEn'],
    ['option_b_en', 'optionBEn'],
    ['option_c_en', 'optionCEn'],
    ['option_d_en', 'optionDEn'],
    ['option_a_ar', 'optionAAr'],
    ['option_b_ar', 'optionBAr'],
    ['option_c_ar', 'optionCAr'],
    ['option_d_ar', 'optionDAr'],
    ['explanation_en', 'explanationEn'],
    ['explanation_ar', 'explanationAr'],
  ];
  for (const [dbKey, jsKey] of fields) {
    if (body[dbKey] !== undefined || body[jsKey] !== undefined) {
      patch[dbKey] = String(body[dbKey] ?? body[jsKey] ?? '').trim();
    }
  }
  if (body.correct_option !== undefined || body.correctOption !== undefined) {
    const correct = normalizeOption(body.correct_option ?? body.correctOption);
    if (!correct) return { error: 'Invalid correct_option' };
    patch.correct_option = correct;
  }
  if (body.points !== undefined) patch.points = Number(body.points) || 10;
  if (body.sort_order !== undefined || body.sortOrder !== undefined) {
    patch.sort_order = Number(body.sort_order ?? body.sortOrder) || 0;
  }
  if (body.is_active !== undefined || body.isActive !== undefined) {
    patch.is_active = body.is_active !== false && body.isActive !== false;
  }

  const { data, error } = await supabaseAdmin
    .from('quiz_questions')
    .update(patch)
    .eq('id', questionId)
    .select('*')
    .single();
  if (error) throw error;
  if (!data) return { error: 'Question not found' };
  return { question: mapQuestionForAdmin(data) };
}

async function deleteQuestion(supabaseAdmin, questionId) {
  const { error } = await supabaseAdmin
    .from('quiz_questions')
    .delete()
    .eq('id', questionId);
  if (error) throw error;
  return { ok: true };
}

module.exports = {
  BADGE_DEFS,
  getQuizForLandmarkSlug,
  submitQuizAnswer,
  getStudentStats,
  getLeaderboard,
  listQuizzesForAdmin,
  getQuizAdminDetail,
  upsertQuizForLandmark,
  createQuestion,
  updateQuestion,
  deleteQuestion,
};
