import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';

class const WeatherRefreshBody({
  required final RefreshCallback onRefresh,
  final List<Widget> children = const [],
  final Widget? status,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: onRefresh,
    child: status == null
        ? ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(ELayout.spaceLg),
            children: children,
          )
        : CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverFillViewport(delegate: SliverChildListDelegate([status!])),
            ],
          ),
  );
}
