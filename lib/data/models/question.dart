/// `QuestionResource` from the Kwaty API.
class Question {
  final int id;
  final String body;
  final bool answered; // status == 'answered'
  final String? answer;
  final String? answerReference;
  final DateTime submittedAt;
  final DateTime? answeredAt;

  const Question({
    required this.id,
    required this.body,
    required this.answered,
    this.answer,
    this.answerReference,
    required this.submittedAt,
    this.answeredAt,
  });

  factory Question.fromJson(Map<String, dynamic> json) => Question(
    id: (json['id'] as num).toInt(),
    body: json['body'] as String? ?? '',
    answered: json['status'] == 'answered',
    answer: json['answer'] as String?,
    answerReference: json['answer_reference'] as String?,
    submittedAt:
        DateTime.tryParse(json['submitted_at'] as String? ?? '')?.toLocal() ??
        DateTime.now(),
    answeredAt: DateTime.tryParse(
      json['answered_at'] as String? ?? '',
    )?.toLocal(),
  );
}

/// `GET /questions/quota`
class QuestionQuota {
  final bool acceptingQuestions;
  final int limit;
  final int periodMonths;
  final int used;
  final int? remaining; // null when unlimited

  const QuestionQuota({
    required this.acceptingQuestions,
    required this.limit,
    required this.periodMonths,
    required this.used,
    this.remaining,
  });

  bool get canAsk =>
      acceptingQuestions && (remaining == null || remaining! > 0);

  factory QuestionQuota.fromJson(Map<String, dynamic> json) => QuestionQuota(
    acceptingQuestions: json['accepting_questions'] as bool? ?? true,
    limit: (json['limit'] as num?)?.toInt() ?? 0,
    periodMonths: (json['period_months'] as num?)?.toInt() ?? 0,
    used: (json['used'] as num?)?.toInt() ?? 0,
    remaining: (json['remaining'] as num?)?.toInt(),
  );
}
