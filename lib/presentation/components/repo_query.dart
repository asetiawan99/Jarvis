import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../domain/agenda_repository.dart';
import 'state_views.dart';

/// Menjalankan query repository dan mengulanginya setiap kali data berubah.
/// Data lama tetap tampil selama query ulang berjalan.
class RepoQuery<T> extends StatefulWidget {
  const RepoQuery({
    required this.query,
    required this.builder,
    this.queryKey,
    super.key,
  });

  final Future<T> Function(AgendaRepository repo) query;
  final Widget Function(BuildContext context, T data) builder;

  /// Ubah nilai ini untuk memaksa query ulang (mis. tanggal terpilih).
  final Object? queryKey;

  @override
  State<RepoQuery<T>> createState() => _RepoQueryState<T>();
}

class _RepoQueryState<T> extends State<RepoQuery<T>> {
  AgendaRepository? _repo;
  T? _data;
  Object? _error;
  bool _loaded = false;
  int _generation = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final repo = AppScope.of(context).repository;
    if (!identical(repo, _repo)) {
      _repo?.removeListener(_run);
      _repo = repo..addListener(_run);
      _run();
    }
  }

  @override
  void didUpdateWidget(RepoQuery<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.queryKey != widget.queryKey) _run();
  }

  void _run() {
    final generation = ++_generation;
    unawaited(
      widget
          .query(_repo!)
          .then(
            (value) {
              if (!mounted || generation != _generation) return;
              setState(() {
                _data = value;
                _error = null;
                _loaded = true;
              });
            },
            onError: (Object e, StackTrace st) {
              // Dicatat agar galat muat data bisa dilacak lewat logcat.
              debugPrint('RepoQuery gagal: $e');
              debugPrint('$st');
              if (!mounted || generation != _generation) return;
              setState(() {
                _error = e;
                _loaded = true;
              });
            },
          ),
    );
  }

  @override
  void dispose() {
    _repo?.removeListener(_run);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return ErrorView(onRetry: _run);
    }
    if (!_loaded) return const LoadingView();
    return widget.builder(context, _data as T);
  }
}
