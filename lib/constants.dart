import 'package:flutter/material.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter_svg/svg.dart';
import 'package:retry/retry.dart';
import 'package:moneymynd/groups/createorjoingroup.dart';
import 'package:moneymynd/groups/initiatesplit.dart';
import 'package:moneymynd/notebooks/addtransaction.dart';
import 'package:moneymynd/notebooks/createnotebook.dart';

class AppColors {
  static const Color black = Color(0xFF1E201E);
  static const Color primary = Color(0xFF008B8B); // Color(0xFFFF6578);
  static const Color background = Color(0xFFF2F2F2);
  static const Color secondary = Color.fromARGB(255, 194, 227, 227);
  static const Color error = Color(0xFFDC3545);
  static const Color lightgrey = Color(0xFFD3D3D3);
  static const Color white = Colors.white;
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFE8EEEE);
  static const Color textMuted = Color(0xFF6B7280);
  static const Color success = Color(0xFF238636);
  static const Color warning = Color(0xFFE0A100);
  static const Color expense = Color(0xFFB42318);
  static const Color income = Color(0xFF027A48);
}

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry margin;
  final EdgeInsetsGeometry padding;
  final Color color;
  final double radius;

  const AppCard({
    required this.child,
    this.margin = const EdgeInsets.symmetric(horizontal: 8.0),
    this.padding = const EdgeInsets.all(12.0),
    this.color = AppColors.surface,
    this.radius = 8.0,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.lightgrey, width: 0.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withOpacity(0.05),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

class AppOutlinedActionButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final double minWidth;

  const AppOutlinedActionButton({
    required this.label,
    required this.onTap,
    this.icon,
    this.minWidth = 96,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8.0),
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minWidth: minWidth, minHeight: 32),
        padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 6.0),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(8.0),
          border: Border.all(color: AppColors.primary, width: 0.7),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, color: AppColors.primary, size: 14),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontFamily: 'Montserrat_500', fontSize: 12.0, color: AppColors.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AppPrimaryActionButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final double minWidth;

  const AppPrimaryActionButton({
    required this.label,
    required this.onTap,
    this.icon,
    this.minWidth = 108,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8.0),
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minWidth: minWidth, minHeight: 36),
        padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8.0),
          color: AppColors.black,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, color: AppColors.white, size: 15),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontFamily: 'Montserrat_600', fontSize: 12.0, color: AppColors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AppSectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? action;

  const AppSectionHeader({
    required this.title,
    required this.subtitle,
    this.action,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: AppColors.black, fontSize: 18, fontFamily: 'Montserrat_600'),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 10, fontFamily: 'Montserrat_400'),
                ),
              ],
            ),
          ),
          if (action != null) ...[
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 132),
              child: action!,
            ),
          ],
        ],
      ),
    );
  }
}

class AppEmptyState extends StatelessWidget {
  final String assetPath;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final double topSpacing;
  final bool svg;

  const AppEmptyState({
    required this.assetPath,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.topSpacing = 72,
    this.svg = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final image = svg ? SvgPicture.asset(assetPath, width: 112) : Image.asset(assetPath, width: 112);

    return Center(
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, topSpacing, 24, 24),
        child: AppCard(
          margin: EdgeInsets.zero,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ColorFiltered(
                colorFilter: const ColorFilter.matrix(<double>[
                  0.2126, 0.7152, 0.0722, 0, 0,
                  0.2126, 0.7152, 0.0722, 0, 0,
                  0.2126, 0.7152, 0.0722, 0, 0,
                  0, 0, 0, 1, 0,
                ]),
                child: image,
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.black, fontFamily: 'Montserrat_600', fontSize: 15),
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textMuted, fontFamily: 'Montserrat_400', fontSize: 11.5),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 18),
                AppPrimaryActionButton(label: actionLabel!, onTap: onAction!, icon: Icons.add),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class CustomTextField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final String labelText;
  final IconData prefixIcon;
  final TextInputType keyboardType;

  const CustomTextField({
    required this.controller,
    required this.hintText,
    required this.labelText,
    required this.prefixIcon,
    required this.keyboardType,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 24.0),
      child: TextField(
        controller: controller,
        cursorColor: AppColors.black,
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: const TextStyle(color: Colors.grey, fontFamily: 'Montserrat_400', fontSize: 12.8),
          labelText: labelText,
          labelStyle: const TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400', fontSize: 12.8),
          floatingLabelBehavior: FloatingLabelBehavior.always,
          border: OutlineInputBorder(
            borderSide: const BorderSide(color: AppColors.black),
            borderRadius: BorderRadius.circular(8.0),
          ),
          enabledBorder: OutlineInputBorder(
            borderSide: const BorderSide(color: AppColors.black),
            borderRadius: BorderRadius.circular(8.0),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: const BorderSide(color: AppColors.black),
            borderRadius: BorderRadius.circular(8.0),
          ),
          prefixIcon: Icon(
            prefixIcon,
            color: AppColors.black,
            size: 18,
          ),
          contentPadding: const EdgeInsets.symmetric(
            vertical: 16.0,
            horizontal: 8.0,
          ),
        ),
        textAlign: TextAlign.left,
        keyboardType: keyboardType,
        textCapitalization: TextCapitalization.sentences,
        style: const TextStyle(color: AppColors.black, fontSize: 12.8, fontFamily: 'Montserrat_400'),
      ),
    );
  }
}

class SnackbarUtils {
  static void AwesomeSnackBar({
    required BuildContext context,
    required String title,
    required String message,
    required ContentType contentType,
  }) {
    if (context.mounted) {
      final snackBar = SnackBar(
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        margin: const EdgeInsets.only(bottom: 0, left: 16, right: 16),
        content: AwesomeSnackbarContent(
          title: title,
          message: message,
          contentType: contentType,
        ),
      );

      Future.delayed(const Duration(milliseconds: 1000), () {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(snackBar);
        }
      });
    }
  }

  static void SimpleSnackBar ({
    required BuildContext context,
    required String message,
    required Color backgroundColor,
    required Color textColor,
    Duration duration = const Duration(seconds: 2),
  }) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: backgroundColor,
        content: Text(
          message,
          style: TextStyle(color: textColor),
        ),
        duration: duration,
      ));
    }
  }
}

class LoadingPage extends StatelessWidget {
  const LoadingPage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: CircularProgressIndicator(
          color: AppColors.black,
        ),
      ),
    );
  }
}

class SomethingNullPage extends StatelessWidget {
  const SomethingNullPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ColorFiltered(
              colorFilter: ColorFilter.matrix(
                <double>[
                  0.2126, 0.7152, 0.0722, 0, 0, // Red channel
                  0.2126, 0.7152, 0.0722, 0, 0, // Green channel
                  0.2126, 0.7152, 0.0722, 0, 0, // Blue channel
                  0, 0, 0, 1, 0, // Alpha channel
                ],
              ),
              child: SvgPicture.asset(
                'assets/images/nullimage.svg',
                width: 128,
              ),
            ),
            SizedBox(
              height: 16,
            ),
            Text('Some data did not load please retry again !!', style: const TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400', fontSize: 12.8)),
            SizedBox(
              height: 36,
            ),
          ],
        ),
      ),
    );
  }
}

//  error
class ErrorSnapshotPage extends StatelessWidget {
  const ErrorSnapshotPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ColorFiltered(
              colorFilter: ColorFilter.matrix(
                <double>[
                  0.2126, 0.7152, 0.0722, 0, 0, // Red channel
                  0.2126, 0.7152, 0.0722, 0, 0, // Green channel
                  0.2126, 0.7152, 0.0722, 0, 0, // Blue channel
                  0, 0, 0, 1, 0, // Alpha channel
                ],
              ),
              child: Image.asset(
                'assets/images/error.png',
                // height: 128,
                width: 128,
              ),
            ),
            SizedBox(
              height: 16,
            ),
            Text('Some error occured please try again !!', style: const TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400', fontSize: 12.8)),
            SizedBox(
              height: 36,
            ),
          ],
        ),
      ),
    );
  }
}
//  connecting
class ConnectingPage extends StatefulWidget {
  const ConnectingPage({super.key});

  @override
  State<ConnectingPage> createState() => _ConnectingPageState();
}

class _ConnectingPageState extends State<ConnectingPage> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<int> _dotCount;

  @override
  void initState() {
    super.initState();

    // Initialize the AnimationController
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1), // Duration for a full cycle
    )..repeat(); // Repeats the animation indefinitely

    // Define an IntTween to animate between 0 and 3
    _dotCount = IntTween(begin: 0, end: 3).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose(); // Dispose of the controller to free resources
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ColorFiltered(
              colorFilter: ColorFilter.matrix(
                <double>[
                  0.2126, 0.7152, 0.0722, 0, 0, // Red channel
                  0.2126, 0.7152, 0.0722, 0, 0, // Green channel
                  0.2126, 0.7152, 0.0722, 0, 0, // Blue channel
                  0, 0, 0, 1, 0, // Alpha channel
                ],
              ),
              child: Image.asset(
                'assets/images/connecting.png',
                // height: 128,
                width: 128,
              ),
            ),
            AnimatedBuilder(
              animation: _dotCount,
              builder: (context, child) {
                return Text("Connecting" + "." * _dotCount.value, style: const TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400', fontSize: 16));
              },
            ),
          ],
        ),
      ),
    );
  }
}

final RetryPolicy = RetryOptions(
  maxAttempts: 3, // Retry up to 5 times
  delayFactor: const Duration(seconds: 2), // Delay between retries
);

class NoNotebookPage extends StatelessWidget {
  // const NoNotebookPage({super.key});
  final double height;

  const NoNotebookPage({
    required this.height,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      assetPath: 'assets/images/notebook.png',
      title: 'No notebooks yet',
      message: 'Create one to start organizing your expenses.',
      actionLabel: 'Create',
      topSpacing: height,
      onAction: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => CreateNotebook()),
        );
      },
    );
  }
}

class NoGroupsPage extends StatelessWidget {
  const NoGroupsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      assetPath: 'assets/images/group.png',
      title: 'No groups yet',
      message: 'Create or join a group to settle shared expenses.',
      actionLabel: 'Create',
      onAction: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => CreateOrJoinGroup()),
        );
      },
    );
  }
}

class NoActivityPage extends StatelessWidget {
  // const NoActivityPage({super.key});

  final bool isbuttonneeded;
  final String? groupuid;

  const NoActivityPage({
    required this.isbuttonneeded,
    this.groupuid,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      assetPath: 'assets/images/writing.png',
      title: 'No activity yet',
      message: 'Add a split when your group has its first shared expense.',
      actionLabel: isbuttonneeded ? 'Add Activity' : null,
      topSpacing: 96,
      onAction: isbuttonneeded
          ? () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => InitiateSplit(groupuid: groupuid ?? "")),
              );
            }
          : null,
    );
  }
}

class NoTransactionPage extends StatelessWidget {
  // const NoTransactionPage({super.key});

  final bool isbuttonneeded;
  final String? notebookuid;
  final String? notebookname;
  final List<dynamic>? notebookcategories;

  const NoTransactionPage({
    required this.isbuttonneeded,
    this.notebookuid,
    this.notebookname,
    this.notebookcategories,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      assetPath: 'assets/images/writing.png',
      title: 'No transactions yet',
      message: 'Add an expense to start building this notebook report.',
      actionLabel: isbuttonneeded ? 'Add Transaction' : null,
      topSpacing: 16,
      onAction: isbuttonneeded
          ? () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => AddTransaction(notebookuid: notebookuid ?? "", notebookname: notebookname ?? "", notebookcategories: notebookcategories ?? [])),
              );
            }
          : null,
    );
  }
}

class NoDebtListPage extends StatelessWidget {
  const NoDebtListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppEmptyState(
      assetPath: 'assets/images/nosettle.png',
      title: 'Nothing to settle',
      message: 'You are all caught up for now.',
      topSpacing: 128,
    );
  }
}

// Color(0xFFEACB64),
// Color(0xFF4E432F),
// Color(0xFF72CCE8),
// // onSurfaceVariant : Color(0xFFFF6578),
// Color(0xFFF38F9A),
// onPrimary : Color(0xFFA5E179),
// surface : Color(0xFF4E432F),
// background : Color(0xFF373C4B),
// onSecondary : Color(0xFFE1E3E4),
// onBackground: Color(0xFF828A9A),
// secondary : Color(0xFF55393D),
// primaryContainer : Color(0xFF394634),
// error : Color(0xFFF69C5E),
// onError : Color(0xFF354157),

/*
// Primary Colors
static const Color primary = Color(0xFF6200EE); // Example primary color
static const Color primaryLight = Color(0xFFBB86FC); 
static const Color primaryDark = Color(0xFF3700B3);

// Secondary Colors
static const Color secondary = Color(0xFF03DAC6);
static const Color secondaryDark = Color(0xFF018786);

// Background Colors
static const Color background = Color(0xFFF2F2F2);
static const Color cardBackground = Color(0xFFFFFFFF);

// Text Colors
static const Color textPrimary = Color(0xFF212121); // Dark gray
static const Color textSecondary = Color(0xFF757575); // Light gray

// Custom Grayscale Colors
static const Color white = Colors.white;
static const Color black = Colors.black;
static const Color grayLight = Color(0xFFEEEEEE);
static const Color gray = Color(0xFF9E9E9E);
static const Color grayDark = Color(0xFF616161);

// Alert Colors
static const Color success = Color(0xFF28A745);
static const Color warning = Color(0xFFFFC107);
static const Color error = Color(0xFFDC3545);
*/

/*
'auth_uid': user.uid,
'auth_email': _emailController.text.trim().toString(),
'auth_displayname': _displaynameController.text.trim().toString(),
'auth_isanon': false,
'auth_accesslevel': "user",
'nkbs_notebooks': [],
'nkbs_transactions': [],
'sptx_groups': [],
'sptx_activity': [],
'sptx_delta': 0.0,
'sptx_upiid': _upiController.text.trim().toString(),
'sptx_nicknames': [],
*/

/*
nkbs_notebookid: ""
nkbs_notebookname: ""
nkbs_notebookcategories: ""
nkbs_notebookdescription: ""
nkbs_notebookcreatedat: ""
nkbs_notebooktransactions: ""
*/

/*
sptx_groupactivity
sptx_groupcategories
sptx_groupcreatedat
sptx_groupdirectbalancing
sptx_groupoptimisedbalancing
sptx_groupcode
sptx_groupid
sptx_groupname
sptx_groupmembers
sptx_grouptransactions
*/

// 'id': groupuid,
// 'groupCode': groupCode,
// 'createdAt': Timestamp.now(),
// 'groupName': grpname,
// 'members': [
//   {"uid": FirebaseAuth.instance.currentUser?.uid.toString(), "displayname": currentUserUsername}
// ],
// 'categories': categoriesCreated,
// 'transactions': [],
// 'activity': [],
// 'directBalancing': [],
// 'optimizedBalancing': [],
// 'groupowner' : {uid, displayname}
