import 'package:jitan_models/jitan_models.dart';

/// What the tablet is showing. One screen at a time; each comes back to
/// [Scanning] by itself, so a shared tablet is never left on someone's name.
sealed class TerminalView {
  const TerminalView();
}

class Starting extends TerminalView {
  const Starting();
}

/// Connect this tablet (Figma `1489:94`), with what went wrong (`1494:101`).
class Connecting extends TerminalView {
  const Connecting({this.problem = ConnectProblem.none});

  final ConnectProblem problem;
}

enum ConnectProblem { none, expired, unreadable, noConnection }

/// This tablet is ready (Figma `1494:51`).
class TabletReady extends TerminalView {
  const TabletReady(this.terminal);

  final TerminalInfo terminal;
}

/// The camera is the home screen (Figma `1489:2`), with a note when a code
/// wasn't read (`1489:51`).
class Scanning extends TerminalView {
  const Scanning({this.unreadable = false});

  final bool unreadable;
}

/// Checked in, checked out, or the same scan again (Figma `1489:28`,
/// `1494:2`, `1494:18`). [qrCode] proves who changes the project; it stays in
/// memory only as long as this screen does.
class Registered extends TerminalView {
  const Registered(this.result, this.qrCode, {this.held = false});

  final TerminalScanResult result;
  final String qrCode;

  /// Touched: the countdown stopped, so there is time to tap Change.
  final bool held;
}

/// A later scan the same day: "Check out, or change project?" (Figma
/// `1805:2`, `1806:2`). Nothing is registered until they answer; [scan] is
/// sent again, with its own moment, when they check out.
class CheckOutOrProject extends TerminalView {
  const CheckOutOrProject(this.result, this.scan);

  final TerminalScanResult result;
  final TerminalScanRequest scan;
}

/// What are you working on? (Figma `1824:3`).
class ChoosingProject extends TerminalView {
  const ChoosingProject(this.result, this.qrCode, {this.failed = false});

  final TerminalScanResult result;
  final String qrCode;
  final bool failed;
}

/// What Undo needs to take a switch back (Figma `1824:137`): who it was for,
/// the moment it was made, and what they were choosing from. In memory only
/// as long as the result shows.
typedef SwitchMade = ({String qrCode, DateTime at, TerminalScanResult before});

/// "You're now working on …" (Figma `1754:2`, `1824:137`), right after a
/// project was chosen: what the server stored, and from when. [undoFailed]:
/// Undo could not be sent.
class ProjectChanged extends TerminalView {
  const ProjectChanged(this.result, this.made, {this.undoFailed = false});

  final TerminalScanResult result;
  final SwitchMade made;
  final bool undoFailed;
}

/// "You've stopped working on …" (Figma `1803:67`): still checked in, on no
/// project from [result]'s time.
class ProjectStopped extends TerminalView {
  const ProjectStopped(this.result, this.projectName, this.made, {this.undoFailed = false});

  final TerminalScanResult result;
  final String projectName;
  final SwitchMade made;
  final bool undoFailed;
}

/// The search of every active project (Figma `1824:155`).
/// [matches] is `null` while the first ones are on their way.
class FindingProject extends TerminalView {
  const FindingProject(this.result, this.qrCode, {this.matches, this.failed = false});

  final TerminalScanResult result;
  final String qrCode;
  final List<MyProject>? matches;
  final bool failed;
}

/// Ask HR (Figma `1489:77`). [outsideHours]: the scan was outside
/// 05:00–19:00, which Jitan doesn't register (D52).
class SeeHr extends TerminalView {
  const SeeHr({this.outsideHours = false});

  final bool outsideHours;
}

/// Jitan can't be reached, even after sending the scan once more (Figma
/// `1494:34`, D42). The scan may have been stored, so the text doesn't say
/// that nothing was registered (review M11).
class NoConnection extends TerminalView {
  const NoConnection();
}

/// A visitor: arriving or leaving? (Figma `1757:15`).
class VisitorWelcome extends TerminalView {
  const VisitorWelcome();
}

/// Who they are and who they came for (Figma `1757:29`, `1757:47`).
/// [problemField] is the field the server refused; [failed] that it could
/// not be sent.
class VisitorArriving extends TerminalView {
  const VisitorArriving({this.problemField, this.failed = false});

  final String? problemField;
  final bool failed;
}

/// "Welcome, Sarah" (Figma `1757:78`).
class VisitorCheckedIn extends TerminalView {
  const VisitorCheckedIn(this.visit);

  final TabletVisit visit;
}

/// A visitor who leaves gives their phone number (Figma `1757:92`).
/// [matches] is `null` until a whole number was looked up.
class VisitorLeaving extends TerminalView {
  const VisitorLeaving({this.matches, this.failed = false});

  final List<TabletVisit>? matches;
  final bool failed;
}

/// "Goodbye, Sarah" (Figma `1757:109`).
class VisitorCheckedOut extends TerminalView {
  const VisitorCheckedOut(this.visit);

  final TabletVisit visit;
}
