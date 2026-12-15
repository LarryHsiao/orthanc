/// Where a ticket's status falls in Jira's three-stage workflow; it picks the
/// colour of the card's status pill.
enum StatusStage { toDo, inProgress, done }

/// The stage Jira's `statusCategory.key` names, or null for one it does not
/// (Jira's own `undefined` among them).
StatusStage? statusStageOf(Object? categoryKey) => switch (categoryKey) {
  'new' => StatusStage.toDo,
  'indeterminate' => StatusStage.inProgress,
  'done' => StatusStage.done,
  _ => null,
};

/// The short facts a ticket card lays out around its summary. A null
/// [assignee] means the ticket is unassigned; any other null means Jira did
/// not say.
class TicketFacts {
  const TicketFacts({
    required this.key,
    this.type,
    this.status,
    this.stage,
    this.priority,
    this.assignee,
  });

  final String key;
  final String? type;
  final String? status;
  final StatusStage? stage;
  final String? priority;
  final String? assignee;

  @override
  bool operator ==(Object other) =>
      other is TicketFacts &&
      other.key == key &&
      other.type == type &&
      other.status == status &&
      other.stage == stage &&
      other.priority == priority &&
      other.assignee == assignee;

  @override
  int get hashCode => Object.hash(key, type, status, stage, priority, assignee);
}
