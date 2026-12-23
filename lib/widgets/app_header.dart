import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../core/utils.dart';
import '../screens/cart/cart_screen.dart';
import '../screens/main_shell.dart';
import '../screens/account/notifications_screen.dart';
import '../screens/search/search_screen.dart';
import '../state/account_provider.dart';
import '../state/cart_provider.dart';
import '../state/settings_provider.dart';
import 'brand.dart';
import 'common.dart';

/// The header on every page, like the mobile website: back arrow (pushed pages), store logo
/// and bag on the store's header gradient, with the search box underneath. A
/// page's own title, buttons and tabs go in a row below it. The title row folds
/// away while the page is scrolled down; the rest stays.
class AppHeader extends StatefulWidget implements PreferredSizeWidget {
  final Widget? title;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;

  /// Replaces the back button.
  final Widget? leading;

  /// Replaces the "Search here..." box (the search page puts its text field here).
  final Widget? search;
  final bool showSearch;

  const AppHeader({super.key, this.title, this.actions, this.bottom, this.leading, this.search, this.showSearch = true});

  static const double _bar = 48, _searchRow = 46, _titleRow = 46;

  bool get _hasTitleRow => title != null || (actions?.isNotEmpty ?? false);

  @override
  Size get preferredSize =>
      Size.fromHeight(_bar + (showSearch ? _searchRow : 0) + (_hasTitleRow ? _titleRow : 0) + (bottom?.preferredSize.height ?? 0));

  @override
  State<AppHeader> createState() => _AppHeaderState();
}

class _AppHeaderState extends State<AppHeader> {
  ScrollNotificationObserverState? _observer;
  bool _folded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _observer?.removeListener(_onScroll);
    _observer = ScrollNotificationObserver.maybeOf(context)?..addListener(_onScroll);
  }

  @override
  void dispose() {
    _observer?.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll(ScrollNotification n) {
    final m = n.metrics;
    if (m.axis != Axis.vertical) return;
    var folded = _folded;
    // folding makes the page taller: only fold when there is enough left to
    // scroll, or it would jump back to the top and unfold again
    if (m.pixels > 24 && m.maxScrollExtent > 60) folded = true;
    if (m.pixels <= 4 || (n is OverscrollNotification && n.overscroll < 0)) folded = false;
    if (folded != _folded) setState(() => _folded = folded);
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: _folded ? 0 : 1),
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        builder: (context, open, _) => _header(context, open),
      );

  /// [open] is how much of the title row shows, 1 to 0.
  Widget _header(BuildContext context, double open) {
    final on = AppColors.store.onHeader;
    final title = widget.title;
    final actions = widget.actions;
    final bottom = widget.bottom;
    final showSearch = widget.showSearch;
    const bar = AppHeader._bar, searchRow = AppHeader._searchRow, titleRow = AppHeader._titleRow;
    final folded = widget._hasTitleRow ? titleRow * (1 - open) : 0.0;
    final below = widget.preferredSize.height - bar - folded;

    final appBar = AppBar(
      toolbarHeight: bar,
      titleSpacing: 0,
      automaticallyImplyLeading: false,
      backgroundColor: AppColors.store.header.first,
      foregroundColor: on,
      scrolledUnderElevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      flexibleSpace: DecoratedBox(decoration: BoxDecoration(gradient: AppColors.headerGradient), child: const SizedBox.expand()),
      // the tab pages have no back arrow: the logo sits at the left edge
      leadingWidth: widget.leading != null || (ModalRoute.of(context)?.canPop ?? false) ? null : 16,
      leading: widget.leading ?? _Back(color: on),
      // a tap on the logo goes home, from any page
      title: Semantics(
        button: true,
        label: 'Home',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => MainShell.current?.goTo(ShellTab.home),
          child: SizedBox(height: bar, child: Align(alignment: Alignment.centerLeft, widthFactor: 1, child: _HeaderLogo(color: on))),
        ),
      ),
      // notifications and cart are on every page, always
      actions: [_NotificationButton(color: on), _BagButton(color: on), const SizedBox(width: 8)],
      bottom: PreferredSize(
        preferredSize: Size.fromHeight(below),
        child: Column(
          children: [
            if (showSearch)
              SizedBox(
                height: searchRow,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: widget.search ?? SearchBarButton(onTap: () => context.push(const SearchScreen()), hint: 'Search here...', height: 38),
                ),
              ),
            if (widget._hasTitleRow)
              SizedBox(
                height: titleRow * open,
                child: ClipRect(
                  child: OverflowBox(
                    minHeight: titleRow,
                    maxHeight: titleRow,
                    alignment: Alignment.bottomCenter,
                    child: _TitleRow(title: title, actions: actions),
                  ),
                ),
              ),
            if (bottom != null) Theme(data: _onHeaderTheme(context), child: Material(type: MaterialType.transparency, child: bottom)),
          ],
        ),
      ),
    );
    // shorter than the preferred size while folded: the page moves up with it
    return SizedBox(height: MediaQuery.paddingOf(context).top + bar + below, child: appBar);
  }
}

/// The theme of a page's own buttons and tabs: in the header's colours.
ThemeData _onHeaderTheme(BuildContext context) {
  final on = AppColors.store.onHeader;
  final theme = Theme.of(context);
  final glass = on.withValues(alpha: 0.18);
  final square = RoundedRectangleBorder(borderRadius: BorderRadius.circular(4));
  // the page's buttons and tabs, in the header's own colours
  return theme.copyWith(
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: on,
        backgroundColor: glass,
        shape: square,
        fixedSize: const Size(36, 34),
        minimumSize: const Size(36, 34),
        padding: EdgeInsets.zero,
        iconSize: 20,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: on,
        backgroundColor: glass,
        shape: square,
        minimumSize: const Size(0, 34),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    ),
    tabBarTheme: theme.tabBarTheme.copyWith(
      labelColor: on,
      unselectedLabelColor: on.withValues(alpha: 0.72),
      indicatorColor: on,
      dividerColor: Colors.transparent,
    ),
  );
}

/// A page's title and buttons, in the header's colours.
class _TitleRow extends StatelessWidget {
  final Widget? title;
  final List<Widget>? actions;
  const _TitleRow({this.title, this.actions});

  @override
  Widget build(BuildContext context) {
    final on = AppColors.store.onHeader;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 9, 6),
      child: Theme(
        data: _onHeaderTheme(context),
        child: IconTheme.merge(
          data: IconThemeData(color: on),
          child: Row(
            children: [
              Expanded(
                child: DefaultTextStyle(
                  style: context.tt.titleMedium!.copyWith(fontSize: 17, fontWeight: FontWeight.w800, color: on),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  child: title ?? const SizedBox.shrink(),
                ),
              ),
              for (final a in actions ?? const <Widget>[]) Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: a),
            ],
          ),
        ),
      ),
    );
  }
}

/// A page title with a small count beside it ("My Cart  4 items").
class HeaderTitle extends StatelessWidget {
  final String text;
  final String? count;
  const HeaderTitle(this.text, {super.key, this.count});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis)),
          if (count != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(4)),
              child: Text(count!, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF1F2937))),
            ),
          ],
        ],
      );
}

/// The back arrow on pushed pages; the tab pages have none.
class _Back extends StatelessWidget {
  final Color color;
  const _Back({required this.color});

  @override
  Widget build(BuildContext context) => (ModalRoute.of(context)?.canPop ?? false) ? BackButton(color: color) : const SizedBox.shrink();
}

class _NotificationButton extends StatelessWidget {
  final Color color;
  const _NotificationButton({required this.color});

  @override
  Widget build(BuildContext context) {
    final count = context.watch<AccountProvider>().unreadNotifications;
    return IconButton(
      tooltip: 'Notifications',
      onPressed: () async {
        // already there: don't open the page on top of itself
        if (context.findAncestorWidgetOfExactType<NotificationsScreen>() != null) return;
        final navigator = Navigator.of(context);
        if (await ensureLoggedIn(context) && navigator.mounted) navigator.context.push(const NotificationsScreen());
      },
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text(count > 99 ? '99+' : '$count'),
        backgroundColor: AppColors.accent,
        textColor: const Color(0xFF1F2937),
        child: Icon(Icons.notifications_none_rounded, size: 27, color: color),
      ),
    );
  }
}

class _BagButton extends StatelessWidget {
  final Color color;
  const _BagButton({required this.color});

  @override
  Widget build(BuildContext context) {
    final count = context.watch<CartProvider>().count;
    return IconButton(
      tooltip: 'Cart',
      onPressed: () => context.findAncestorWidgetOfExactType<CartScreen>() == null ? context.push(const CartScreen(standalone: true)) : null,
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text(count > 99 ? '99+' : '$count'),
        backgroundColor: AppColors.accent,
        textColor: const Color(0xFF1F2937),
        child: Icon(Icons.shopping_bag_outlined, size: 27, color: color),
      ),
    );
  }
}

/// Settings > General > Mobile Header logo; until one is uploaded (or if it
/// can't load), the app's mark and the store name.
class _HeaderLogo extends StatelessWidget {
  final Color color;
  const _HeaderLogo({required this.color});

  @override
  Widget build(BuildContext context) {
    final url = context.select<SettingsProvider, String>((s) => s.mobileHeaderLogo);
    final fallback = Align(
      alignment: Alignment.centerLeft,
      child: FittedBox(fit: BoxFit.scaleDown, child: VendoraLogo(size: 27, textColor: color)),
    );
    if (url.isEmpty) return fallback;
    return Image.network(
      url,
      height: 28,
      width: 170,
      fit: BoxFit.contain,
      alignment: Alignment.centerLeft,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}
