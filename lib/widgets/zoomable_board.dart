import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Controls zoom and pan of a [ZoomableBoard].
class ZoomableBoardController extends ChangeNotifier {
  ZoomableBoardController({this.padding = 8.0});

  final double padding;

  double _scale = 1.0;
  Offset _offset = Offset.zero;
  Size _viewportSize = Size.zero;
  Size _contentSize = Size.zero;
  double _minInitialScale = 0.0;
  bool _initialized = false;

  double get scale => _scale;
  Offset get offset => _offset;
  bool get isZoomed => (_scale - _fitScale).abs() > 0.05;

  double get _fitScale {
    if (_viewportSize.isEmpty || _contentSize.isEmpty) return 1.0;
    final availW = math.max(1.0, _viewportSize.width - padding * 2);
    final availH = math.max(1.0, _viewportSize.height - padding * 2);
    return math.min(availW / _contentSize.width, availH / _contentSize.height);
  }

  double get minScale => math.min(_fitScale * 0.85, 0.5);
  double get maxScale => math.max(_fitScale * 4.5, 3.8);

  void updateMetrics(
    Size viewportSize,
    Size contentSize, {
    double minInitialScale = 0.0,
  }) {
    final contentChanged = _contentSize != contentSize;
    final viewportChanged = _viewportSize != viewportSize;
    _viewportSize = viewportSize;
    _contentSize = contentSize;
    _minInitialScale = minInitialScale;

    if (!_initialized || contentChanged) {
      _initialized = true;
      fitToViewport(notify: false);
    } else if (viewportChanged) {
      _offset = _clampOffset(_offset, _scale);
    }
  }

  void fitToViewport({bool notify = true, bool forceWholeBoard = false}) {
    if (_viewportSize.isEmpty || _contentSize.isEmpty) return;
    final targetScale =
        forceWholeBoard ? _fitScale : math.max(_fitScale, _minInitialScale);
    _scale = targetScale.clamp(minScale, maxScale);
    final scaledW = _contentSize.width * _scale;
    final scaledH = _contentSize.height * _scale;
    _offset = Offset(
      scaledW <= _viewportSize.width
          ? (_viewportSize.width - scaledW) / 2
          : padding,
      scaledH <= _viewportSize.height
          ? (_viewportSize.height - scaledH) / 2
          : padding,
    );
    if (notify) notifyListeners();
  }

  /// Transforms a viewport-local point into logical content coordinates.
  Offset viewportToContent(Offset localPoint) {
    return (localPoint - _offset) / _scale;
  }

  void applyZoomPan({
    required double newScale,
    required Offset focalViewportPoint,
    required Offset panDelta,
  }) {
    final clampedScale = newScale.clamp(minScale, maxScale);
    final focalContent = (focalViewportPoint - _offset) / _scale;
    final rawOffset =
        focalViewportPoint + panDelta - focalContent * clampedScale;
    _scale = clampedScale;
    _offset = _clampOffset(rawOffset, _scale);
    notifyListeners();
  }

  void applyPan(Offset delta) {
    _offset = _clampOffset(_offset + delta, _scale);
    notifyListeners();
  }

  Offset _clampOffset(Offset raw, double scale) {
    if (_viewportSize.isEmpty || _contentSize.isEmpty) return raw;
    final scaledW = _contentSize.width * scale;
    final scaledH = _contentSize.height * scale;
    final marginX = _viewportSize.width * 0.35;
    final marginY = _viewportSize.height * 0.35;

    double x = raw.dx;
    double y = raw.dy;

    if (scaledW <= _viewportSize.width) {
      final center = (_viewportSize.width - scaledW) / 2;
      x = raw.dx.clamp(center - marginX * 0.35, center + marginX * 0.35);
    } else {
      x = raw.dx.clamp(_viewportSize.width - scaledW - marginX, marginX);
    }

    if (scaledH <= _viewportSize.height) {
      final center = (_viewportSize.height - scaledH) / 2;
      y = raw.dy.clamp(center - marginY * 0.35, center + marginY * 0.35);
    } else {
      y = raw.dy.clamp(_viewportSize.height - scaledH - marginY, marginY);
    }

    return Offset(x, y);
  }
}

/// High-performance viewport that routes:
/// - 1 finger: zero-latency raw pointer callbacks in logical board coordinates
/// - 2 fingers: smooth pinch-to-zoom & pan (automatically cancels active 1-finger gesture)
/// - Mouse wheel (desktop/web): smooth focal-point zoom
class ZoomableBoard extends StatefulWidget {
  const ZoomableBoard({
    super.key,
    required this.controller,
    required this.contentSize,
    required this.child,
    this.minInitialScale = 0.0,
    this.onSinglePointerDown,
    this.onSinglePointerMove,
    this.onSinglePointerUp,
    this.onSinglePointerCancel,
    this.allowSingleFingerPanWhenZoomed = false,
  });

  final ZoomableBoardController controller;
  final Size contentSize;
  final Widget child;
  final double minInitialScale;
  final void Function(Offset contentPoint, Offset viewportPoint)?
      onSinglePointerDown;
  final void Function(Offset contentPoint, Offset viewportPoint)?
      onSinglePointerMove;
  final void Function(Offset contentPoint, Offset viewportPoint)?
      onSinglePointerUp;
  final VoidCallback? onSinglePointerCancel;

  /// If true (e.g., Minesweeper), dragging with 1 finger beyond slop pans the
  /// board instead of selecting cells.
  final bool allowSingleFingerPanWhenZoomed;

  @override
  State<ZoomableBoard> createState() => _ZoomableBoardState();
}

class _ZoomableBoardState extends State<ZoomableBoard> {
  final Map<int, Offset> _pointers = {};
  int? _singlePointerId;
  Offset? _singleStartViewport;
  bool _singleFingerPanning = false;
  bool _multiTouchActive = false;
  double? _lastPinchDistance;
  Offset? _lastPinchFocal;

  static const double _panSlop = 10.0;

  void _handlePointerDown(PointerDownEvent event) {
    _pointers[event.pointer] = event.localPosition;

    if (_pointers.length == 1 && !_multiTouchActive) {
      _singlePointerId = event.pointer;
      _singleStartViewport = event.localPosition;
      _singleFingerPanning = false;
      final contentPt = widget.controller.viewportToContent(event.localPosition);
      widget.onSinglePointerDown?.call(contentPt, event.localPosition);
    } else if (_pointers.length >= 2) {
      if (!_multiTouchActive) {
        _multiTouchActive = true;
        _singlePointerId = null;
        _singleFingerPanning = false;
        widget.onSinglePointerCancel?.call();
      }
      _syncPinchBaseline();
    }
  }

  void _handlePointerMove(PointerMoveEvent event) {
    final prevPos = _pointers[event.pointer];
    _pointers[event.pointer] = event.localPosition;

    if (_multiTouchActive) {
      if (_pointers.length >= 2) {
        final pts = _pointers.values.take(2).toList();
        final focal = (pts[0] + pts[1]) / 2;
        final dist = (pts[0] - pts[1]).distance;
        if (_lastPinchDistance != null &&
            _lastPinchDistance! > 1.0 &&
            _lastPinchFocal != null) {
          final scaleFactor = dist / _lastPinchDistance!;
          final panDelta = focal - _lastPinchFocal!;
          widget.controller.applyZoomPan(
            newScale: widget.controller.scale * scaleFactor,
            focalViewportPoint: focal,
            panDelta: panDelta,
          );
        }
        _lastPinchDistance = dist;
        _lastPinchFocal = focal;
      }
      return;
    }

    if (event.pointer == _singlePointerId) {
      if (widget.allowSingleFingerPanWhenZoomed) {
        if (!_singleFingerPanning && _singleStartViewport != null) {
          if ((event.localPosition - _singleStartViewport!).distance >
              _panSlop) {
            _singleFingerPanning = true;
            widget.onSinglePointerCancel?.call();
          }
        }
        if (_singleFingerPanning && prevPos != null) {
          widget.controller.applyPan(event.localPosition - prevPos);
          return;
        }
      }

      final contentPt = widget.controller.viewportToContent(event.localPosition);
      widget.onSinglePointerMove?.call(contentPt, event.localPosition);
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    _pointers.remove(event.pointer);

    if (_multiTouchActive) {
      if (_pointers.length >= 2) {
        _syncPinchBaseline();
      } else {
        _lastPinchDistance = null;
        _lastPinchFocal = null;
      }
      if (_pointers.isEmpty) {
        _multiTouchActive = false;
      }
      return;
    }

    if (event.pointer == _singlePointerId) {
      final wasPanning = _singleFingerPanning;
      _singlePointerId = null;
      _singleStartViewport = null;
      _singleFingerPanning = false;
      if (!wasPanning) {
        final contentPt =
            widget.controller.viewportToContent(event.localPosition);
        widget.onSinglePointerUp?.call(contentPt, event.localPosition);
      }
    }
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    _pointers.remove(event.pointer);
    if (event.pointer == _singlePointerId) {
      _singlePointerId = null;
      _singleStartViewport = null;
      _singleFingerPanning = false;
      widget.onSinglePointerCancel?.call();
    }
    if (_pointers.isEmpty) {
      _multiTouchActive = false;
      _lastPinchDistance = null;
      _lastPinchFocal = null;
    }
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent) {
      final factor = event.scrollDelta.dy > 0 ? 0.9 : 1.1;
      widget.controller.applyZoomPan(
        newScale: widget.controller.scale * factor,
        focalViewportPoint: event.localPosition,
        panDelta: Offset.zero,
      );
    }
  }

  void _syncPinchBaseline() {
    if (_pointers.length < 2) return;
    final pts = _pointers.values.take(2).toList();
    _lastPinchFocal = (pts[0] + pts[1]) / 2;
    _lastPinchDistance = (pts[0] - pts[1]).distance;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportSize = Size(constraints.maxWidth, constraints.maxHeight);
        widget.controller.updateMetrics(
          viewportSize,
          widget.contentSize,
          minInitialScale: widget.minInitialScale,
        );

        return ClipRect(
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _handlePointerDown,
            onPointerMove: _handlePointerMove,
            onPointerUp: _handlePointerUp,
            onPointerCancel: _handlePointerCancel,
            onPointerSignal: _handlePointerSignal,
            child: AnimatedBuilder(
              animation: widget.controller,
              builder: (context, child) {
                final matrix = Matrix4.identity()
                  ..translateByDouble(
                    widget.controller.offset.dx,
                    widget.controller.offset.dy,
                    0,
                    1,
                  )
                  ..scaleByDouble(
                    widget.controller.scale,
                    widget.controller.scale,
                    1,
                    1,
                  );
                return Transform(
                  transform: matrix,
                  alignment: Alignment.topLeft,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: widget.contentSize.width,
                      height: widget.contentSize.height,
                      child: child,
                    ),
                  ),
                );
              },
              child: widget.child,
            ),
          ),
        );
      },
    );
  }
}
