import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 全局下拉菜单管理器
class DropdownManager {
  static final DropdownManager _instance = DropdownManager._internal();
  factory DropdownManager() => _instance;
  DropdownManager._internal();

  CustomDropdownState? _currentOpenDropdown;

  void registerOpenDropdown(CustomDropdownState dropdown) {
    // 如果有其他下拉菜单打开，先关闭它
    if (_currentOpenDropdown != null && _currentOpenDropdown != dropdown) {
      _currentOpenDropdown!._closeDropdown();
    }
    _currentOpenDropdown = dropdown;
  }

  void unregisterDropdown(CustomDropdownState dropdown) {
    if (_currentOpenDropdown == dropdown) {
      _currentOpenDropdown = null;
    }
  }

  void closeAllDropdowns() {
    if (_currentOpenDropdown != null) {
      _currentOpenDropdown!._closeDropdown();
      _currentOpenDropdown = null;
    }
  }
}

/// 自定义下拉选择组件
class CustomDropdown extends StatefulWidget {
  /// 下拉选项列表
  final List<DropdownItem> items;

  /// 当前选中的值
  final dynamic selectedValue;

  /// 选择回调
  final ValueChanged<dynamic> onChanged;

  /// 组件宽度（可选，为null时自适应）
  final double? width;

  /// 组件高度
  final double height;

  /// 显示文本
  final String displayText;

  /// 是否显示下拉箭头
  final bool showArrow;

  /// 背景颜色
  final Color backgroundColor;

  /// 文本颜色
  final Color textColor;

  /// 选中项背景颜色
  final Color selectedBackgroundColor;

  /// 选中项文本颜色
  final Color selectedTextColor;

  /// 边框圆角
  final double borderRadius;

  /// 下拉菜单最大高度
  final double maxDropdownHeight;

  const CustomDropdown({
    Key? key,
    required this.items,
    required this.selectedValue,
    required this.onChanged,
    required this.displayText,
    this.width,
    this.height = 28,
    this.showArrow = true,
    this.backgroundColor = const Color(0xFFF6F6F6),
    this.textColor = const Color(0xFF636366),
    this.selectedBackgroundColor = const Color.fromRGBO(136, 74, 255, 0.1),
    this.selectedTextColor = const Color(0xFF884AFF),
    this.borderRadius = 40,
    this.maxDropdownHeight = 200,
  }) : super(key: key);

  @override
  CustomDropdownState createState() => CustomDropdownState();
}

class CustomDropdownState extends State<CustomDropdown>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _animation;
  OverlayEntry? _overlayEntry;
  final LayerLink _layerLink = LayerLink();
  bool _isOpen = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 250),
      vsync: this,
    );
    _animation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    _closeDropdown();
    super.dispose();
  }

  /// 切换下拉菜单状态
  void _toggleDropdown() {
    if (_isOpen) {
      _closeDropdown();
    } else {
      _openDropdown();
    }
  }

  /// 打开下拉菜单
  void _openDropdown() {
    if (_isOpen) return;

    // 注册当前下拉菜单为活跃状态
    DropdownManager().registerOpenDropdown(this);

    _isOpen = true;
    _animationController.forward();

    _overlayEntry = _createOverlayEntry();
    Overlay.of(context)?.insert(_overlayEntry!);
  }

  /// 关闭下拉菜单
  void _closeDropdown() {
    if (!_isOpen) return;

    _isOpen = false;
    DropdownManager().unregisterDropdown(this);
    _animationController.reverse().then((_) {
      _overlayEntry?.remove();
      _overlayEntry = null;
    });
  }

  /// 计算下拉选项所需的最小宽度
  double _calculateMinDropdownWidth() {
    double maxWidth = 0;

    for (DropdownItem item in widget.items) {
      // 创建TextPainter来测量文本宽度
      final textPainter = TextPainter(
        text: TextSpan(
          text: item.title,
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.normal,
          ),
        ),
        maxLines: 1,
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();

      // 计算包含内边距和图标的总宽度
      double itemWidth =
          textPainter.size.width + 32.w + 20.w; // 左右内边距16.w + 选中图标16.w
      if (itemWidth > maxWidth) {
        maxWidth = itemWidth;
      }
    }

    // 确保最小宽度不小于80.w
    return maxWidth < 80.w ? 90.w : maxWidth;
  }

  /// 创建覆盖层条目
  OverlayEntry _createOverlayEntry() {
    RenderBox renderBox = context.findRenderObject() as RenderBox;
    Size size = renderBox.size;
    Offset offset = renderBox.localToGlobal(Offset.zero);

    // 计算下拉选项所需的最小宽度
    double minDropdownWidth = _calculateMinDropdownWidth();
    double dropdownWidth =
        minDropdownWidth > size.width ? minDropdownWidth : size.width;

    return OverlayEntry(
      builder: (context) => Stack(
        children: [
          // 全屏透明遮罩，用于捕获点击事件
          Positioned.fill(
            child: GestureDetector(
              onTap: _closeDropdown,
              child: Container(
                color: Colors.transparent,
              ),
            ),
          ),
          // 下拉菜单内容
          Positioned(
            width: dropdownWidth,
            left: offset.dx - (dropdownWidth - size.width) / 2, // 居中对齐
            top: offset.dy + size.height + 4.h,
            child: Material(
              elevation: 0,
              color: Colors.transparent,
              child: AnimatedBuilder(
                animation: _animation,
                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(0, -10.h * (1 - _animation.value)),
                    child: Opacity(
                      opacity: _animation.value,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8.r),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 8,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: _buildDropdownContent(),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建下拉菜单内容
  Widget _buildDropdownContent() {
    return Container(
      constraints: BoxConstraints(
        maxHeight: widget.maxDropdownHeight.h,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: widget.items.asMap().entries.map((entry) {
            int index = entry.key;
            DropdownItem item = entry.value;
            bool isSelected = item.value == widget.selectedValue;

            return GestureDetector(
              onTap: () {
                widget.onChanged(item.value);
                _closeDropdown();
              },
              child: Container(
                width: double.infinity,
                height: 40.h,
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                decoration: BoxDecoration(
                  color: isSelected
                      ? widget.selectedBackgroundColor
                      : Colors.transparent,
                  borderRadius: index == 0
                      ? BorderRadius.only(
                          topLeft: Radius.circular(8.r),
                          topRight: Radius.circular(8.r),
                        )
                      : index == widget.items.length - 1
                          ? BorderRadius.only(
                              bottomLeft: Radius.circular(8.r),
                              bottomRight: Radius.circular(8.r),
                            )
                          : BorderRadius.zero,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        style: TextStyle(
                          color: isSelected
                              ? widget.selectedTextColor
                              : widget.textColor,
                          fontSize: 14.sp,
                          fontWeight:
                              isSelected ? FontWeight.w500 : FontWeight.normal,
                        ),
                      ),
                    ),
                    if (isSelected)
                      Icon(
                        Icons.check,
                        size: 16.w,
                        color: widget.selectedTextColor,
                      ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _layerLink,
      child: GestureDetector(
        onTap: _toggleDropdown,
        child: Container(
          width: widget.width?.w,
          height: widget.height.h,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius.r),
            color: widget.backgroundColor,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12.w),
            child: Row(
              mainAxisSize:
                  widget.width == null ? MainAxisSize.min : MainAxisSize.max,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  widget.displayText,
                  style: TextStyle(
                    color: widget.textColor,
                    fontSize: 12.sp,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                if (widget.showArrow) ...[
                  SizedBox(width: 2.w),
                  AnimatedRotation(
                    turns: _isOpen ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      Icons.arrow_drop_down,
                      size: 14.w,
                      color: widget.textColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 下拉选项数据模型
class DropdownItem {
  /// 显示文本
  final String title;

  /// 选项值
  final dynamic value;

  /// 图标（可选）
  final IconData? icon;

  const DropdownItem({
    required this.title,
    required this.value,
    this.icon,
  });
}
