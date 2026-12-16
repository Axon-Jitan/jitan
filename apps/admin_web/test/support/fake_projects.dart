import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';

import 'fake_locations.dart';

/// A project as the server describes it: a client site in Mouscron, or (with
/// [workshopId]) internal work there.
ProjectDetails projectDetails({
  int id = 3,
  String sapNumber = 'P-1042',
  String name = 'Office refurbishment',
  bool active = true,
  int? workshopId,
  DateTime? lastUsed,
}) => ProjectDetails(
  summary: ProjectSummary(
    id: id,
    sapNumber: sapNumber,
    name: name,
    isClientSite: workshopId == null,
    isActive: active,
    placeName: workshopId == null ? 'Mouscron' : 'Almeco workshop',
    lastUsed: lastUsed,
  ),
  site: workshopId == null ? location(id, '$sapNumber $name') : null,
  workshopId: workshopId,
);

/// Stand-in for [ProjectsApi]: an in-memory list; every call is recorded.
class FakeProjectsApi implements ProjectsApi {
  List<ProjectDetails> projects = [];
  ApiClientException? fail;

  @override
  Future<List<ProjectSummary>> list() async {
    if (fail case final failure?) throw failure;
    return [for (final p in projects) p.summary];
  }

  @override
  Future<ProjectDetails> find(int projectId) async {
    if (fail case final failure?) throw failure;
    return projects.firstWhere((p) => p.summary.id == projectId);
  }
}
