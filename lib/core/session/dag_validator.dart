import 'package:lernapp/core/fsrs/fsrs_models.dart';

/// Model for `concept_nodes` table rows.
class ConceptNode {
  const ConceptNode({
    required this.conceptId,
    required this.moduleId,
    required this.title,
    required this.summaryMd,
    this.sortOrder = 0,
    this.status = 'active',
    required this.updatedAtUtc,
  });

  factory ConceptNode.fromMap(Map<String, Object?> map) {
    return ConceptNode(
      conceptId: map['concept_id']! as String,
      moduleId: map['module_id']! as String,
      title: map['title']! as String,
      summaryMd: map['summary_md']! as String,
      sortOrder: map['sort_order']! as int,
      status: map['status']! as String,
      updatedAtUtc: map['updated_at_utc']! as int,
    );
  }

  final String conceptId;
  final String moduleId;
  final String title;
  final String summaryMd;
  final int sortOrder;
  final String status;
  final int updatedAtUtc;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'concept_id': conceptId,
      'module_id': moduleId,
      'title': title,
      'summary_md': summaryMd,
      'sort_order': sortOrder,
      'status': status,
      'updated_at_utc': updatedAtUtc,
    };
  }
}

/// Model for `concept_prerequisites` table rows (one directed graph edge).
class ConceptPrerequisite {
  const ConceptPrerequisite({
    required this.conceptId,
    required this.prerequisiteConceptId,
  });

  factory ConceptPrerequisite.fromMap(Map<String, Object?> map) {
    return ConceptPrerequisite(
      conceptId: map['concept_id']! as String,
      prerequisiteConceptId: map['prerequisite_concept_id']! as String,
    );
  }

  final String conceptId;
  final String prerequisiteConceptId;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'concept_id': conceptId,
      'prerequisite_concept_id': prerequisiteConceptId,
    };
  }
}

/// Kinds of prerequisite graph violations.
enum DagIssueType { selfReference, missingNode, cycle }

/// A single prerequisite graph violation.
class DagIssue {
  const DagIssue(this.type, this.conceptIds);

  final DagIssueType type;

  /// Self reference: `[a]`. Missing node: `[concept, missingId]`, where either
  /// end may be the unknown one. Cycle: `[a, b, c, a]`, starting at the
  /// lexicographically smallest member.
  final List<String> conceptIds;

  @override
  String toString() => '${type.name}: ${conceptIds.join(' -> ')}';
}

/// Result of validating a prerequisite graph.
class DagValidationResult {
  const DagValidationResult({
    required this.issues,
    required this.topologicalOrder,
  });

  final List<DagIssue> issues;

  /// Concept ids with prerequisites first. Empty when the graph is invalid.
  final List<String> topologicalOrder;

  bool get isValid => issues.isEmpty;
}

/// Deterministic prerequisite graph checks according to SPEC_V4.md Teil 2.1.
class DagValidator {
  const DagValidator();

  static const Set<String> _satisfyingStates = <String>{
    LifecycleState.inSrs,
    LifecycleState.mastered,
  };

  /// Reports self references, missing nodes and cycles of any depth.
  ///
  /// The result does not depend on the order of the arguments.
  DagValidationResult validate({
    required Iterable<String> conceptIds,
    required Iterable<ConceptPrerequisite> prerequisites,
  }) {
    final List<String> sortedIds = conceptIds.toSet().toList()..sort();
    final Set<String> known = sortedIds.toSet();
    final Map<String, List<String>> graph = <String, List<String>>{
      for (final String id in sortedIds) id: <String>[],
    };
    final List<DagIssue> issues = <DagIssue>[];

    for (final ConceptPrerequisite edge in _sortedUnique(prerequisites)) {
      final String from = edge.conceptId;
      final String to = edge.prerequisiteConceptId;
      if (from == to) {
        issues.add(DagIssue(DagIssueType.selfReference, <String>[from]));
      } else if (!known.contains(from) || !known.contains(to)) {
        issues.add(DagIssue(DagIssueType.missingNode, <String>[from, to]));
      } else {
        graph[from]!.add(to);
      }
    }

    final List<String> order = <String>[];
    final Set<String> done = <String>{};
    for (final String root in sortedIds) {
      _visit(root, graph, done, order, issues);
    }

    return DagValidationResult(
      issues: List<DagIssue>.unmodifiable(issues),
      topologicalOrder: issues.isEmpty
          ? List<String>.unmodifiable(order)
          : const <String>[],
    );
  }

  /// Returns [conceptStates] with every `LOCKED` concept moved to `INTRODUCED`
  /// once all direct prerequisites are `IN_SRS` or `MASTERED`.
  ///
  /// Concepts without an entry count as `LOCKED`. All other states are kept.
  Map<String, String> unlockConcepts({
    required Iterable<String> conceptIds,
    required Iterable<ConceptPrerequisite> prerequisites,
    required Map<String, String> conceptStates,
  }) {
    final Set<String> blocked = <String>{
      for (final ConceptPrerequisite edge in prerequisites)
        if (!_satisfyingStates
            .contains(conceptStates[edge.prerequisiteConceptId]))
          edge.conceptId,
    };
    return <String, String>{
      for (final String id in conceptIds)
        id: switch (conceptStates[id] ?? LifecycleState.locked) {
          LifecycleState.locked => blocked.contains(id)
              ? LifecycleState.locked
              : LifecycleState.introduced,
          final String state => state,
        },
    };
  }

  /// Iterative depth-first search, so deep graphs cannot overflow the stack.
  static void _visit(
    String root,
    Map<String, List<String>> graph,
    Set<String> done,
    List<String> order,
    List<DagIssue> issues,
  ) {
    if (done.contains(root)) return;
    final List<String> path = <String>[root];
    final Map<String, int> positionOnPath = <String, int>{root: 0};
    final List<int> nextEdge = <int>[0];

    while (path.isNotEmpty) {
      final String node = path.last;
      final List<String> targets = graph[node]!;
      if (nextEdge.last == targets.length) {
        path.removeLast();
        nextEdge.removeLast();
        positionOnPath.remove(node);
        done.add(node);
        order.add(node);
        continue;
      }
      final String target = targets[nextEdge.last++];
      final int? cycleStart = positionOnPath[target];
      if (cycleStart != null) {
        issues.add(
          DagIssue(
            DagIssueType.cycle,
            _normalizeCycle(path.sublist(cycleStart)),
          ),
        );
      } else if (!done.contains(target)) {
        positionOnPath[target] = path.length;
        path.add(target);
        nextEdge.add(0);
      }
    }
  }

  static List<String> _normalizeCycle(List<String> members) {
    int start = 0;
    for (int i = 1; i < members.length; i++) {
      if (members[i].compareTo(members[start]) < 0) start = i;
    }
    return List<String>.unmodifiable(<String>[
      ...members.sublist(start),
      ...members.sublist(0, start),
      members[start],
    ]);
  }

  static List<ConceptPrerequisite> _sortedUnique(
    Iterable<ConceptPrerequisite> prerequisites,
  ) {
    final Set<(String, String)> seen = <(String, String)>{};
    return <ConceptPrerequisite>[
      for (final ConceptPrerequisite edge in prerequisites)
        if (seen.add((edge.conceptId, edge.prerequisiteConceptId))) edge,
    ]..sort((ConceptPrerequisite a, ConceptPrerequisite b) {
        final int byConcept = a.conceptId.compareTo(b.conceptId);
        return byConcept != 0
            ? byConcept
            : a.prerequisiteConceptId.compareTo(b.prerequisiteConceptId);
      });
  }
}
