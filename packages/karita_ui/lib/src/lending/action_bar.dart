/// 詳細の下部に固定する操作バーと、そこから開く追加ダイアログ（2026-09-20）。
///
/// ## 置き場所は仕様が決めている
///
/// **Navbar の直上に置く**。本文には両方と重ならない下余白を確保する。
///
/// **外殻（`shell/shell.dart`）は触らない。** 詳細の本文を [Column] にして [Expanded] の下へ
/// 並べれば、`Scaffold` の `bottomNavigationBar` のすぐ上に出る。**下余白も計算しなくてよい**
/// — モックが `.selection-mode .screen { padding-bottom: 134px }` でやっているのは、
/// `position: fixed` のバーが本文へ重なるからである。
///
/// ## 取消は一括、追加はカーリルから
///
/// 取消の理由は [LendingSelection] に書いてある。**追加の入口は［カーリルで探す］1つである**
/// （2026-11-29）。以前あった［台帳から追加］は廃止した — 利用者は本が台帳に在るかを知らず、
/// 知っていても選ぶ理由が無い。カーリル経由でも台帳に在る書誌は ISBN で再利用される。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:karita_app/karita_app.dart';

import '../density.dart';
import '../libraries/state.dart';
import '../libraries/wording.dart';
import '../reservation/state.dart';
import '../shell/navigation.dart';
import 'shared.dart';
import 'state.dart';
import 'wording.dart';

/// 詳細の下部バー。**カーリルはいつでも、取消の確定は選択中だけ出る。**
class LendingActionBar extends ConsumerWidget {
  const LendingActionBar(this.systemId, {super.key});

  final String systemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final selection = ref.watch(lendingSelectionProvider);
    final density = ref.watch(densityProvider);
    // **台帳から消えたシステムでは追加を出さない**（2026-09-20）。常用館を設定しに行く先が
    // 無く、受取館のリンクを押せなくしてあるのと同じ理由である。取消はそれでもできる。
    final known = ref.watch(libraryProvider(systemId)) != null;
    if (!known && !selection.active) return const SizedBox.shrink();

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          // 取消の選択中は確定ボタンを優先して隠す。
          if (known && !selection.active)
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey('lending.calil.open'),
                style: FilledButton.styleFrom(
                  minimumSize: Size(0, density.control),
                ),
                onPressed: () => _openCalil(context, ref),
                child: const Text('カーリルで探す（新しい本）'),
              ),
            ),
          if (selection.active)
            Row(
              spacing: 8,
              children: [
                // モックの `.bar-selection` は `.8fr 2fr`。**確定のほうを広く取る。**
                Expanded(
                  flex: 2,
                  child: OutlinedButton(
                    key: const ValueKey('lending.cancel.dismiss'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size(0, density.control),
                    ),
                    onPressed: ref.read(lendingSelectionProvider.notifier).end,
                    child: const Text('解除'),
                  ),
                ),
                Expanded(
                  flex: 5,
                  child: FilledButton(
                    key: const ValueKey('lending.cancel.commit'),
                    style: FilledButton.styleFrom(
                      minimumSize: Size(0, density.control),
                    ),
                    onPressed: selection.count == 0
                        ? null
                        : () {
                            ref
                                .read(lendingProvider.notifier)
                                .cancelSelected(selection.loanIds);
                            ref.read(lendingSelectionProvider.notifier).end();
                          },
                    child: Text(
                      lendingCancelCommitLabel(selection.count),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// カーリルを開いて予約を始める。この区を初期選択にし、保存後はここへ戻る。
  ///
  /// **常用館が決まっていない区では、カーリルを開く前に止めて図書館管理へ渡す。**
  /// `lending.md` §4 は「予約画面が保存直前に止め、図書館管理での設定へ誘導する」としている。
  /// **同じ規則を、本を探させる前に満たす** — 受取館は記録の必須項目なので、常用館が
  /// 決まっていない区では本を選んでも必ず `preferred-branch` で弾かれる。
  Future<void> _openCalil(BuildContext context, WidgetRef ref) async {
    final preferred = ref.read(preferredBranchProvider(systemId));
    if (preferred.state != PreferredBranchState.resolved) {
      await _openPreferredBranchGate(context, ref, preferred);
      return;
    }
    if (!context.mounted) return;
    if (!await _settlePendingDraft(context, ref)) return;
    await ref.read(reservationProvider.notifier).startFromLending(systemId);
  }

  /// **予約画面に登録途中の本があれば、カーリルを開く前に止める**（2026-11-29）。
  ///
  /// 止めないと、送った本は受信待ちへ回り、タブも替わらず、この区から始めた文脈（区の初期
  /// 選択と保存後の戻り先）も失われる。手入力の下書きも止める — 届いた本が黙って置き換え、
  /// 入力が消えるからである。
  ///
  /// **受信待ちがあるとき（と保存中）は［予約画面で続ける］だけにする。** 取り消しても受信待ちの
  /// 先頭が次の下書きになり、同じ確認にまた当たる。
  ///
  /// 戻り値は、カーリルを開いてよいか。
  Future<bool> _settlePendingDraft(BuildContext context, WidgetRef ref) async {
    final reservation = ref.read(reservationProvider);
    final draft = reservation.draft;
    if (draft == null) return true;
    final title = draft.title.trim().isNotEmpty
        ? draft.title.trim()
        : draft.isbn ?? '書名未入力';
    final waiting = reservation.waiting.length;
    final canDiscard = waiting == 0 && !reservation.saving;
    final choice = await showDialog<_PendingChoice>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('lending.pending'),
        title: const Text('予約画面に登録途中の本があります'),
        content: Text(
          [
            '「$title」',
            if (waiting > 0) '受信待ちの$waiting冊も先に登録か取消をしてください。',
          ].join('\n'),
        ),
        actions: [
          TextButton(
            key: const ValueKey('lending.pending.close'),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('閉じる'),
          ),
          if (canDiscard)
            TextButton(
              key: const ValueKey('lending.pending.discard'),
              onPressed: () =>
                  Navigator.of(context).pop(_PendingChoice.discard),
              child: const Text('取り消してカーリルへ'),
            ),
          FilledButton(
            key: const ValueKey('lending.pending.resume'),
            onPressed: () => Navigator.of(context).pop(_PendingChoice.resume),
            child: const Text('予約画面で続ける'),
          ),
        ],
      ),
    );
    switch (choice) {
      case _PendingChoice.resume:
        ref.read(currentTabProvider.notifier).select(ShellTab.reserve);
        return false;
      case _PendingChoice.discard:
        final notifier = ref.read(reservationProvider.notifier);
        notifier.discard();
        // 取消が通らなかった（保存が始まった等）ならカーリルへは進まない。
        return ref.read(reservationProvider).draft == null;
      case null:
        return false;
    }
  }

  Future<void> _openPreferredBranchGate(
    BuildContext context,
    WidgetRef ref,
    PreferredBranch preferred,
  ) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('lending.preferred'),
        title: const Text('常用館が決まっていません'),
        content: Text(
          'この地区の受取館は常用館から決まります'
          '（いまは「${preferredBranchValue(preferred)}」）。'
          '図書館管理で選んでから予約してください。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('閉じる'),
          ),
          TextButton(
            key: const ValueKey('lending.preferred.open'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('図書館管理へ'),
          ),
        ],
      ),
    );
    if (go != true) return;
    // **直したら元の区へ帰す**（2026-09-19 の前例。区ヘッダーの［変更］と同じ経路）。
    openLibrariesFrom(
      ref,
      (notifier) =>
          notifier.openPreferredBranch(systemId, returnTo: ShellTab.lending),
    );
  }
}

enum _PendingChoice { resume, discard }
