import 'dart:math';

import 'package:chou_to_do_core/widgets/loading/loading_widget.dart';
import 'package:flutter/material.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/utils/custom_text_size.dart';
import 'package:chou_to_do_core/utils/responsive.dart';

import 'circle_progressbar.dart';

enum ProgressHudType {
  /// show loading with CupertinoActivityIndicator and text
  loading,

  /// show Icons.check and Text
  success,

  /// show Icons.close and Text
  error,

  /// show circle progress view and text
  progress,
}

/// global hud states stack
final List<ProgressHudState> _globalHuds = [];

ProgressHudState? get _globalHud => _globalHuds.isNotEmpty ? _globalHuds.last : null;

/// show progresshud like ios app
class ProgressHud extends StatefulWidget {
  /// the offsetY of hudview postion from center, default is -50
  final double offsetY;
  final Widget child;

  // max duration for auto dismiss hud
  final Duration? maximumDismissDuration;

  // is must be only one global hud
  final bool isGlobalHud;

  static ProgressHudState? of(BuildContext context) {
    return context.findAncestorStateOfType<ProgressHudState>()!;
  }

  const ProgressHud({
    super.key,
    required this.child,
    this.offsetY = -50,
    this.isGlobalHud = false,
    this.maximumDismissDuration,
  });

  @override
  ProgressHudState createState() => ProgressHudState();

  /// dismiss hud
  static void dismiss() {
    _globalHud?.dismiss();
  }

  /// show hud with type and text
  static void show(ProgressHudType type, String text) {
    _globalHud?.show(type, text);
  }

  /// show loading with text
  static void showLoading({String text = "loading"}) {
    _globalHud?.showLoading(text: text);
  }

  /// show success icon with text and dismiss automatic
  static Future showSuccessAndDismiss({required String text}) async {
    return _globalHud?.showSuccessAndDismiss(text: text);
  }

  /// show error icon with text and dismiss automatic
  static Future showErrorAndDismiss({required String text}) async {
    return _globalHud?.showErrorAndDismiss(text: text);
  }

  /// update progress value and text when ProgressHudType = progress
  ///
  /// should call `show(ProgressHudType.progress, "Loading")` before use
  static void updateProgress(double progress, String text) {
    _globalHud?.updateProgress(progress, text);
  }

  /// show hud and dismiss automatically
  static Future showAndDismiss(ProgressHudType type, String text) async {
    return _globalHud?.showAndDismiss(type, text);
  }
}

class ProgressHudState extends State<ProgressHud> {
  bool _isVisible = false;
  String _text = "";
  double _opacity = 0.0;
  double _progressValue = 0.0;
  ProgressHudType _progressType = ProgressHudType.loading;

  bool _hasBuildAfterShow = false;

  @override
  void initState() {
    if (widget.isGlobalHud) {
      _globalHuds.add(this);
    }
    super.initState();
  }

  @override
  void dispose() {
    if (widget.isGlobalHud) {
      _globalHuds.remove(this);
    }
    super.dispose();
  }

  /// dismiss hud
  void dismiss() {
    if (mounted) {
      setState(() {
        _opacity = 0;
        if (!_hasBuildAfterShow) {
          _isVisible = false;
        }
      });
    }
  }

  /// show hud with type and text
  void show(ProgressHudType type, String text) {
    if (mounted) {
      _text = text;
      _isVisible = true;
      _progressType = type;
      setState(() {
        _opacity = 1;
      });
      _hasBuildAfterShow = false;
    }
  }

  /// show loading with text
  void showLoading({String text = "loading"}) {
    show(ProgressHudType.loading, text);
  }

  /// show success icon with text and dismiss automatic
  Future showSuccessAndDismiss({required String text}) async {
    await showAndDismiss(ProgressHudType.success, text);
  }

  /// show error icon with text and dismiss automatic
  Future showErrorAndDismiss({required String text}) async {
    await showAndDismiss(ProgressHudType.error, text);
  }

  /// update progress value and text when ProgressHudType = progress
  ///
  /// should call `show(ProgressHudType.progress, "Loading")` before use
  void updateProgress(double progress, String text) {
    if (mounted) {
      setState(() {
        _progressValue = progress;
        _text = text;
      });
    }
  }

  /// show hud and dismiss automatically
  Future showAndDismiss(ProgressHudType type, String text) async {
    if (mounted) {
      show(type, text);
      var millisecond = max(500 + text.length * 200, 1000);
      var duration = Duration(milliseconds: millisecond);
      if (widget.maximumDismissDuration != null &&
          widget.maximumDismissDuration!.inMilliseconds <
              duration.inMilliseconds) {
        duration = widget.maximumDismissDuration!;
      }
      await Future.delayed(duration);
      dismiss();
    }
  }

  @override
  Widget build(BuildContext context) {
    _hasBuildAfterShow = true;
    final bool isDesktop = Responsive.isDesktop(context);

    if (isDesktop) {
      return IgnorePointer(
        ignoring: _isVisible,
        child: Material(
          color: Colors.transparent,
          child: SizedBox(
            width: MediaQuery.of(context).size.width,
            height: MediaQuery.of(context).size.height,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Stack(
                children: <Widget>[
                  widget.child,
                  Offstage(
                    offstage: !_isVisible,
                    child: AnimatedOpacity(
                      onEnd: () {
                        if (_opacity == 0 && _isVisible) {
                          setState(() {
                            _isVisible = false;
                          });
                        }
                      },
                      opacity: _opacity,
                      duration: const Duration(milliseconds: 250),
                      child: _isVisible ? _createHud() : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return IgnorePointer(
      ignoring: _isVisible,
      child: Material(
        color: Colors.transparent,
        child: SizedBox(
          width: MediaQuery.of(context).size.width,
          height: MediaQuery.of(context).size.height,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              children: <Widget>[
                widget.child,
                Offstage(
                  offstage: !_isVisible,
                  child: AnimatedOpacity(
                    onEnd: () {
                      if (_opacity == 0 && _isVisible) {
                        // hide
                        setState(() {
                          _isVisible = false;
                        });
                      }
                    },
                    opacity: _opacity,
                    duration: const Duration(milliseconds: 250),
                    child: _isVisible ? _createHud() : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _createHud() {
    final double height = MediaQuery.of(context).size.height;
    double kIconSize = height * .06;
    switch (_progressType) {
      case ProgressHudType.loading:
        var sizeBox = SizedBox(
          width: kIconSize,
          height: kIconSize,
          child: Center(child: LoadingWidget(color: Colors.white)),
          // CupertinoTheme(
          //     data: CupertinoTheme.of(context)
          //         .copyWith(brightness: Brightness.dark),
          //     child: const CupertinoActivityIndicator(
          //         animating: true, radius: 15)),
        );
        return _createHudView(sizeBox);
      case ProgressHudType.error:
        return _createHudView(
          Icon(Icons.close, color: Colors.white, size: kIconSize),
        );
      case ProgressHudType.success:
        return _createHudView(
          Icon(Icons.check, color: Colors.white, size: kIconSize),
        );
      case ProgressHudType.progress:
        var progressWidget = CustomPaint(
          painter: CircleProgressBarPainter(progress: _progressValue),
          size: Size(kIconSize, kIconSize),
        );
        // var progressWidget = LoadingWidget(text: _text);
        return _createHudView(progressWidget);
    }
  }

  Widget _createHudView(Widget child) {
    final double height = MediaQuery.of(context).size.height;
    final bool isDesktop = Responsive.isDesktop(context);

    final Widget hudContainer = Center(
      child: Container(
        decoration: BoxDecoration(
          color: const Color.fromARGB(255, 33, 33, 33),
          borderRadius: BorderRadius.circular(height * 0.022),
        ),
        constraints: const BoxConstraints(minHeight: 130, minWidth: 130),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(padding: const EdgeInsets.all(15), child: child),
              Text(
                _text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: CustomTextSize.size20(context: context),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (isDesktop) {
      return hudContainer;
    }

    return Stack(
      children: <Widget>[
        // do not response touch event
        IgnorePointer(
          ignoring: false,
          child: Container(
            color: Colors.transparent,
            width: double.infinity,
            height: double.infinity,
          ),
        ),
        hudContainer,
      ],
    );
  }
}

