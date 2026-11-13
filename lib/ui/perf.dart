// Mesure du temps par image, pour savoir où passe le temps de l'interface (moteur, dessin du graphe, reste).
//
// Coupée par défaut. Dans la version web, l'adresse « …/?mesure » l'active : un relevé s'écrit dans la console du
// navigateur toutes les 5 secondes, préfixé de « [mesure] ». Interface seulement : le moteur n'est pas touché.

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

class FramePerf {
  FramePerf._();
  static final FramePerf instance = FramePerf._();

  /// Mesure en cours : les compteurs ne bougent que si elle est active.
  bool on = false;

  /// Durée d'une fenêtre de relevé.
  static const Duration window = Duration(seconds: 5);

  // compteurs de la fenêtre en cours, en microsecondes
  int _engineUs = 0, _days = 0, _drawUs = 0, _recordUs = 0;
  final List<int> _build = [], _raster = [], _span = [];
  final Stopwatch _clock = Stopwatch();

  /// Dernier relevé (aussi écrit dans la console).
  String last = '';

  void start() {
    if (on) return;
    on = true;
    _clock.start();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  /// Temps passé dans le moteur pendant une image, et jours calculés.
  void engine(int us, int days) {
    if (!on) return;
    _engineUs += us;
    _days += days;
  }

  /// Temps de dessin d'une vue (enregistrement compris).
  void draw(int us) {
    if (on) _drawUs += us;
  }

  /// Temps d'enregistrement du dessin mis en cache (déjà compté dans [draw]).
  void record(int us) {
    if (on) _recordUs += us;
  }

  void _onTimings(List<FrameTiming> ts) {
    for (final t in ts) {
      _build.add(t.buildDuration.inMicroseconds);
      _raster.add(t.rasterDuration.inMicroseconds);
      _span.add(t.totalSpan.inMicroseconds);
    }
    if (_clock.elapsed >= window) _report();
  }

  static double _mean(List<int> v) => v.isEmpty ? 0 : v.reduce((a, b) => a + b) / v.length / 1000;

  static double _p95(List<int> v) {
    if (v.isEmpty) return 0;
    final s = List<int>.from(v)..sort();
    return s[((s.length - 1) * 0.95).round()] / 1000;
  }

  void _report() {
    final secs = _clock.elapsedMicroseconds / 1e6;
    final n = _build.length;
    String f(double x) => x.toStringAsFixed(1);
    final perFrame = n == 0 ? 0.0 : 1.0 / n / 1000;
    final build = _mean(_build);
    final engine = _engineUs * perFrame, draw = _drawUs * perFrame;
    last = '[mesure] ${f(n / secs)} images/s · ${f(_days / secs)} jours/s · '
        'image : construction ${f(build)} ms (p95 ${f(_p95(_build))}), '
        'rendu ${f(_mean(_raster))} ms (p95 ${f(_p95(_raster))}), '
        'total p95 ${f(_p95(_span))} ms · dont moteur ${f(engine)} ms, '
        'dessin des vues ${f(draw)} ms (enregistrement ${f(_recordUs * perFrame)}), '
        'reste ${f(build - engine - draw)} ms · '
        'moteur ${_days == 0 ? '—' : f(_engineUs / _days / 1000)} ms/jour';
    debugPrint(last);
    _engineUs = _days = _drawUs = _recordUs = 0;
    _build.clear();
    _raster.clear();
    _span.clear();
    _clock
      ..reset()
      ..start();
  }
}
