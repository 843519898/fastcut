import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'toolbox_page.dart';

class Tools extends StatefulWidget {
  const Tools({super.key});

  @override
  _ToolsState createState() => _ToolsState();
}

class _ToolsState extends State<Tools>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 应用生命周期变化处理
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
    );

    return const ToolboxPage(hasBack: false);
  }
}
