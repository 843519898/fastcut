import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../utils/tool/resolve_cdn.dart';
import '../../../../components/cx-components-ui/cx-five-category-popup/cx-five-category-popup.dart';
import '../../../../services/common_service.dart';
import 'custom_dropdown.dart';

class FilterVideo extends StatefulWidget {
  final Function(Map<String, dynamic>) onTypeChange;

  /// 容器内边距
  final EdgeInsets? padding;

  const FilterVideo({
    Key? key,
    required this.onTypeChange,
    this.padding,
  }) : super(key: key);

  @override
  State<FilterVideo> createState() => _FilterVideoState();
}

class _FilterVideoState extends State<FilterVideo> {
  final GlobalKey<CxFiveCategoryPopupState> _categoryPopupKey = GlobalKey();

  // 排序选项 - 与商品榜一致
  final List<Map<String, dynamic>> _rankOptions = [
    {'title': '昨日销量', 'value': 0, 'time': '24h'},
    {'title': '3日销量', 'value': 1, 'time': '3d'},
    {'title': '7日销量', 'value': 2, 'time': '7d'},
    {'title': '30日销量', 'value': 3, 'time': '30d'},
  ];
  int _currentRankType = 2;

  // 素材选项 - 与商品榜一致
  final List<Map<String, dynamic>> _materialOptions = [
    {'title': '全部', 'value': ''},
    {'title': '有素材', 'value': 1},
  ];
  int _currentMaterialIndex = 1;

  // 类目选择相关
  List<Map<String, dynamic>> _categoryList = [];
  List<dynamic> _selectedCategoryList = [];

  @override
  void initState() {
    super.initState();
    _loadCategoryData();
  }

  /// 加载分类数据
  Future<void> _loadCategoryData() async {
    try {
      final res = await getFiveCategoryList({'deep': 4});
      final dynamic list = res is Map ? res['data'] : null;
      if (list != null && mounted) {
        setState(() {
          _categoryList = List<Map<String, dynamic>>.from(list);
        });
      }
    } catch (e) {
      print('获取类目列表失败: $e');
    }
  }

  /// 显示分类选择弹窗
  Future<void> _showCategoryBottomSheet() async {
    if (_categoryList.isEmpty) {
      await _loadCategoryData();
    }
    if (_categoryList.isNotEmpty) {
      _categoryPopupKey.currentState?.showCategoryBottomSheet();
    }
  }

  /// 处理分类选择
  void _handleCategorySelected(List<dynamic> selectedCategories) {
    setState(() {
      _selectedCategoryList = selectedCategories;
    });
    print('分类选择后触发筛选条件变更');
    _handleFilterChange();
  }

  /// 获取分类显示文本
  String _getCategoryDisplayText() {
    if (_selectedCategoryList.isEmpty) {
      return '全部类目';
    }
    return _selectedCategoryList[_selectedCategoryList.length - 1]['cat_name'];
  }

  /// 获取排序显示文本
  String _getRankDisplayText() {
    final rankItem = _rankOptions.firstWhere(
      (item) => item['value'] == _currentRankType,
      orElse: () => _rankOptions.first,
    );
    return '${rankItem['title']}排行';
  }

  /// 获取素材显示文本
  String _getMaterialDisplayText() {
    return _materialOptions[_currentMaterialIndex]['title'];
  }

  /// 处理筛选条件变更
  void _handleFilterChange() {
    Map<String, dynamic> params = {
      'sort': 'product_volume',
      'order_by': 'desc',
      'time': _rankOptions[_currentRankType]['time'],
      'need_material': _materialOptions[_currentMaterialIndex]['value'],
      'category_id': _selectedCategoryList.isNotEmpty
          ? _selectedCategoryList[_selectedCategoryList.length - 1]['id']
          : '-1',
    };

    print('视频榜筛选参数: $params');
    widget.onTypeChange(params);
  }

  /// 处理排序类型变更
  void _handleRankTypeChange(dynamic value) {
    setState(() {
      _currentRankType = value;
    });
    _handleFilterChange();
  }

  /// 处理素材筛选变更
  void _handleMaterialChange(dynamic value) {
    final index = _materialOptions.indexWhere((item) => item['value'] == value);
    if (index != -1) {
      setState(() {
        _currentMaterialIndex = index;
      });
      _handleFilterChange();
    }
  }

  void _onChangeParams() {
    _handleFilterChange();
  }

  /// 构建分类选择器
  Widget _buildCategorySelector() {
    return GestureDetector(
      onTap: _showCategoryBottomSheet,
      child: Container(
        height: 28.h,
        margin: EdgeInsets.only(right: 8.w),
        padding: EdgeInsets.symmetric(horizontal: 12.w),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(40.r),
          color: const Color(0xFFF6F6F6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                _getCategoryDisplayText(),
                style: TextStyle(
                  color: Color(0xFF636366),
                  fontSize: 12.sp,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
            SizedBox(width: 2.w),
            // 下拉箭头
            Icon(
              Icons.arrow_drop_down,
              size: 14.w,
              color: Color(0xFF636366),
            ),
            // 分类弹窗组件
            CxFiveCategoryPopup(
              key: _categoryPopupKey,
              context: context,
              categoryList: _categoryList,
              supportFourthLevel: false,
              onCategorySelected: _handleCategorySelected,
            ),
          ],
        ),
      ),
    );
  }

  /// 构建排序选择器
  Widget _buildRankSelector() {
    return CustomDropdown(
      height: 28,
      displayText: _getRankDisplayText(),
      selectedValue: _currentRankType,
      items: _rankOptions
          .map((item) => DropdownItem(
                title: item['title'],
                value: item['value'],
              ))
          .toList(),
      onChanged: _handleRankTypeChange,
    );
  }

  /// 构建素材选择器
  Widget _buildMaterialSelector() {
    return CustomDropdown(
      height: 28,
      displayText: _getMaterialDisplayText(),
      selectedValue: _materialOptions[_currentMaterialIndex]['value'],
      items: _materialOptions
          .map((item) => DropdownItem(
                title: item['title'],
                value: item['value'],
              ))
          .toList(),
      onChanged: _handleMaterialChange,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: widget.padding ?? EdgeInsets.fromLTRB(12.w, 6.h, 12.w, 0.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // 类目选择
                _buildCategorySelector(),
                // 排序类型选择
                Container(
                  margin: EdgeInsets.only(right: 8.w),
                  child: _buildRankSelector(),
                ),
                // 素材类型选择
                _buildMaterialSelector(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
