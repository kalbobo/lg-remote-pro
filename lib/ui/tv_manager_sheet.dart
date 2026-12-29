import 'package:material_ui/material_ui.dart';
import '../models/tv_models.dart';
import '../state/remote_controller.dart';
import 'theme.dart';
import 'tv_settings_screen.dart';

Future<void> showTvManagerSheet(BuildContext context, RemoteController controller) {
  final p = context.ui3;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: p.l1,
    builder: (ctx) {
      return ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final p = context.ui3;
          final profiles = controller.profiles;
          final activeId = controller.activeTv?.id;

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: p.hairlineStrong,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '選擇要控制的 LG 電視',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: p.text),
                  ),
                  const SizedBox(height: 12),
                  if (profiles.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: Text(
                          '尚未新增任何電視',
                          style: TextStyle(color: p.muted),
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: profiles.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 9),
                        itemBuilder: (context, index) {
                          final tv = profiles[index];
                          final isSelected = tv.id == activeId;
                          return Material(
                            color: isSelected ? p.tintActive : p.l0,
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () {
                                Navigator.of(ctx).pop();
                                controller.selectTv(tv.id);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isSelected ? p.primary : p.hairlineStrong,
                                    width: isSelected ? 1.8 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.tv_rounded,
                                      size: 26,
                                      color: isSelected ? p.primary : p.muted,
                                    ),
                                    const SizedBox(width: 13),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            tv.name,
                                            style: TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w800,
                                              color: p.text,
                                            ),
                                          ),
                                          Text(
                                            tv.ip.isNotEmpty ? tv.ip : '尚未設定 IP',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: p.muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: '設定這台電視',
                                      icon: Icon(Icons.edit_rounded, color: p.textSecondary, size: 20),
                                      onPressed: () {
                                        Navigator.of(ctx).pop();
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => TvSettingsScreen(
                                              controller: controller,
                                              initialProfile: tv,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                    if (isSelected)
                                      Icon(
                                        Icons.circle,
                                        size: 10,
                                        color: controller.status == TvConnectionStatus.connected
                                            ? p.statusGreen
                                            : p.statusWarn,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: p.primary,
                        foregroundColor: p.primaryFg,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => TvSettingsScreen(
                              controller: controller,
                              initialProfile: null,
                            ),
                          ),
                        );
                      },
                      child: const Text(
                        '新增另一台 LG 電視',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}
