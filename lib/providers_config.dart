import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'provider/global.p.dart';
import 'provider/theme_store.p.dart';
import 'provider/user_provider.dart';

List<SingleChildWidget> providersConfig = [
  ChangeNotifierProvider<ThemeStore>(create: (_) => ThemeStore()),
  ChangeNotifierProvider<GlobalStore>(create: (_) => GlobalStore()),
  ChangeNotifierProvider<UserProvider>(create: (_) => UserProvider()),
];
