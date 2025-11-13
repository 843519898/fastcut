import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../utils/tool/resolve_cdn.dart';
import '../../../../components/cx-components-ui/cx-five-category-popup/cx-five-category-popup.dart';
import '../../../../services/common_service.dart';
import 'custom_dropdown.dart';
import 'dart:convert';

/// 商品筛选组件
/// 提供类目选择、排序类型选择、素材筛选等功能
class FilterGoods extends StatefulWidget {
  /// 筛选条件变更回调
  final Function(Map<String, dynamic>) onTypeChange;

  /// 容器内边距
  final EdgeInsets? padding;

  const FilterGoods({
    Key? key,
    required this.onTypeChange,
    this.padding,
  }) : super(key: key);

  @override
  State<FilterGoods> createState() => _FilterGoodsState();
}

class _FilterGoodsState extends State<FilterGoods> {
  // ===========================================
  // 组件状态管理
  // ===========================================

  /// 五级分类弹窗的全局key
  final GlobalKey<CxFiveCategoryPopupState> _categoryPopupKey = GlobalKey();

  /// 当前选中的分类列表
  List<dynamic> _selectedCategoryList = [];

  /// 分类数据列表
  List<Map<String, dynamic>> _categoryList = [];

  /// 当前选中的排序类型
  int _currentRankType = FilterConstants.defaultRankType;

  /// 当前选中的素材筛选索引
  int _currentMaterialIndex = FilterConstants.defaultMaterialIndex;

  // ===========================================
  // 生命周期管理
  // ===========================================

  @override
  void initState() {
    super.initState();
    _loadCategoryData();
  }

  // ===========================================
  // 数据加载
  // ===========================================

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
      debugPrint('获取类目列表失败: $e');
    }
  }

  // ===========================================
  // 事件处理
  // ===========================================

  /// 处理筛选条件变更
  void _handleFilterChange() {
    Map<String, dynamic> params = {
      'rank_type': _currentRankType,
      'need_material': FilterConstants.materialOptions[_currentMaterialIndex]
          ['value'],
    };

    // 根据选中的分类层级设置对应的分类ID
    _setCategoryParams(params);

    widget.onTypeChange(params);
  }

  /// 设置分类参数
  void _setCategoryParams(Map<String, dynamic> params) {
    if (_selectedCategoryList.isNotEmpty) {
      if (_selectedCategoryList.length >= 1) {
        params['cmm_cid'] = _selectedCategoryList[0]['id'];
      }
      if (_selectedCategoryList.length >= 2) {
        params['cmm_cid_snd'] = _selectedCategoryList[1]['id'];
      }
      if (_selectedCategoryList.length >= 3) {
        params['cmm_cid_third'] = _selectedCategoryList[2]['id'];
      }
      if (_selectedCategoryList.length >= 4) {
        params['cmm_cid_fourth'] = _selectedCategoryList[3]['id'];
      }
    }
  }

  /// 处理排序类型变更
  void _handleRankTypeChange(dynamic value) {
    setState(() {
      _currentRankType = value;
      // 如果选择综合销量（value为9），重置分类选择
      if (value == 9) {
        _selectedCategoryList = [];
      }
    });
    _handleFilterChange();
  }

  /// 处理素材筛选变更
  void _handleMaterialChange(dynamic value) {
    final index = FilterConstants.materialOptions
        .indexWhere((item) => item['value'] == value);
    if (index != -1) {
      setState(() {
        _currentMaterialIndex = index;
      });
      _handleFilterChange();
    }
  }

  /// 处理分类选择
  void _handleCategorySelected(List<dynamic> selectedCategories) {
    setState(() {
      _selectedCategoryList = selectedCategories;
    });
    _debugPrintCategories(selectedCategories);
    debugPrint('分类选择后触发筛选条件变更');
    _handleFilterChange();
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

  // ===========================================
  // UI构建方法
  // ===========================================

  /// 获取分类显示文本
  String _getCategoryDisplayText() {
    if (_selectedCategoryList.isEmpty) {
      return '全部类目';
    }
    return _selectedCategoryList[_selectedCategoryList.length - 1]['cat_name'];
  }

  /// 获取排序显示文本
  String _getRankDisplayText() {
    final rankItem = FilterConstants.rankOptions.firstWhere(
      (item) => item['value'] == _currentRankType,
      orElse: () => FilterConstants.rankOptions.first,
    );
    return '${rankItem['title']}排行';
  }

  /// 获取素材显示文本
  String _getMaterialDisplayText() {
    return FilterConstants.materialOptions[_currentMaterialIndex]['title'];
  }

  /// 构建分类选择器
  Widget _buildCategorySelector() {
    // 判断是否为综合销量（禁用状态）
    // bool isDisabled = _currentRankType == 9;
    bool isDisabled = false;

    return GestureDetector(
      onTap: isDisabled ? null : _showCategoryBottomSheet,
      child: Container(
        height: 28.h,
        margin: EdgeInsets.only(right: 8.w),
        padding: EdgeInsets.symmetric(horizontal: 12.w),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(40.r),
          color: isDisabled ? const Color(0xFFF3F3F3) : const Color(0xFFF6F6F6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                _getCategoryDisplayText(),
                style: TextStyle(
                  color: isDisabled
                      ? const Color(0xFFBBBBBB)
                      : const Color(0xFF636366),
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
              color: isDisabled
                  ? const Color(0xFFBBBBBB)
                  : const Color(0xFF636366),
            ),
            // 分类弹窗组件 - 始终渲染，但在禁用状态下不响应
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
      width: null, // 使用自适应宽度
      height: 28,
      displayText: _getRankDisplayText(),
      selectedValue: _currentRankType,
      items: FilterConstants.rankOptions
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
      width: null, // 使用自适应宽度
      height: 28,
      displayText: _getMaterialDisplayText(),
      selectedValue: FilterConstants.materialOptions[_currentMaterialIndex]
          ['value'],
      items: FilterConstants.materialOptions
          .map((item) => DropdownItem(
                title: item['title'],
                value: item['value'],
              ))
          .toList(),
      onChanged: _handleMaterialChange,
    );
  }

  // ===========================================
  // 工具方法
  // ===========================================

  /// 调试打印分类信息
  void _debugPrintCategories(List data) {
    const encoder = JsonEncoder.withIndent('  ');
    final prettyString = encoder.convert(data);
    debugPrint('选中分类: $prettyString');
  }

  // ===========================================
  // 主构建方法
  // ===========================================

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
                // 类目选择 - 综合销量时禁用，其他时正常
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

/// 筛选常量配置
class FilterConstants {
  /// 排序选项
  static const List<Map<String, dynamic>> rankOptions = [
    {'title': '综合', 'value': 9},
    {'title': '昨日销量', 'value': 1},
    {'title': '3日销量', 'value': 2},
    {'title': '7日销量', 'value': 3},
    {'title': '持续好货', 'value': 4},
  ];

  /// 素材选项
  static const List<Map<String, dynamic>> materialOptions = [
    {'title': '全部', 'value': ''},
    {'title': '有素材', 'value': 1},
  ];

  /// 默认排序类型
  static const int defaultRankType = 9;

  /// 默认素材筛选索引
  static const int defaultMaterialIndex = 1;
}
