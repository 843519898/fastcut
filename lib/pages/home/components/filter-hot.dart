import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import './custom_dropdown.dart';
import '../../../components/cx-components-ui/cx-five-category-popup/cx-five-category-popup.dart';
import '../../../services/common_service.dart';

class FilterHot extends StatefulWidget {
  final Function(Map<String, dynamic>) onTypeChange;
  const FilterHot({Key? key, required this.onTypeChange}) : super(key: key);

  @override
  State<FilterHot> createState() => _FilterHotState();
}

class _FilterHotState extends State<FilterHot> {
  final GlobalKey<CxFiveCategoryPopupState> _categoryKey = GlobalKey();

  // 热点类型下拉选择
  final List<Map<String, dynamic>> _hotTypeList = [
    {'title': '电商热点', 'value': '3', 'index': 0},
    {'title': '话题热点', 'value': '4', 'index': 1},
    {'title': '种草热点', 'value': '2', 'index': 2},
    {'title': '平台热点', 'value': '1', 'index': 3},
  ];
  int _currentHotTypeIndex = 0;

  // 排序选择下拉
  final List<Map<String, dynamic>> _rankList = [
    {'title': '实时', 'index': 0, 'value': '1'},
    {'title': '飙升', 'index': 1, 'value': '2'},
  ];
  int _currentRankIndex = 0;

  // 类目选择相关
  List<Map<String, dynamic>> _categoryList = [];
  List<dynamic> _selectedCategoryList = [];

  @override
  void initState() {
    super.initState();
    getType5();
  }

  Future<void> getType5() async {
    try {
      final res = await getFiveCategoryList({'deep': 4});
      final dynamic list = res is Map ? res['data'] : null;
      if (list != null) {
        setState(() {
          _categoryList = List<Map<String, dynamic>>.from(list);
        });
      }
    } catch (e) {
      print('获取类目列表失败: $e');
    }
  }

  Future<void> _showCategoryBottomSheet() async {
    if (_categoryList.isEmpty) {
      await getType5();
    }
    if (_categoryList.isNotEmpty) {
      _categoryKey.currentState?.showCategoryBottomSheet();
    }
  }

  String _onCategoryText() {
    if (_selectedCategoryList.isEmpty) {
      return '全部类目';
    }
    return _selectedCategoryList[_selectedCategoryList.length - 1]['cat_name'];
  }

  /// 处理分类选择
  void _handleCategorySelected(List<dynamic> selectedCategories) {
    setState(() {
      _selectedCategoryList = selectedCategories;
    });
    _onChangeParams();
  }

  void _onChangeParams() {
    Map<String, dynamic> params = {
      'type': _hotTypeList[_currentHotTypeIndex]['value'],
      'rank_type': _rankList[_currentRankIndex]['value'],
    };

    // 设置分类参数 - 使用单一category_id参数，与旧版本保持一致
    if (_selectedCategoryList.isNotEmpty) {
      params['category_id'] =
          _selectedCategoryList[_selectedCategoryList.length - 1]['id']
              .toString();
    } else {
      params['category_id'] = '-1';
    }

    print('热点榜筛选参数: $params');
    widget.onTypeChange(params);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(12.w, 6.h, 12.w, 0.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // 类目选择
          GestureDetector(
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
                      _onCategoryText(),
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
                    key: _categoryKey,
                    context: context,
                    categoryList: _categoryList,
                    supportFourthLevel: true,
                    onCategorySelected: _handleCategorySelected,
                  ),
                ],
              ),
            ),
          ),
          // 热点类型下拉选择
          CustomDropdown(
            items: _hotTypeList
                .asMap()
                .entries
                .map((entry) => DropdownItem(
                      title: entry.value['title'],
                      value: entry.key,
                    ))
                .toList(),
            selectedValue: _currentHotTypeIndex,
            onChanged: (value) {
              setState(() {
                _currentHotTypeIndex = value;
                _onChangeParams();
              });
            },
            displayText: _hotTypeList[_currentHotTypeIndex]['title'],
            width: null,
            height: 28.h,
          ),
          SizedBox(width: 8.w),
          // 排序选择下拉
          CustomDropdown(
            items: _rankList
                .map((item) => DropdownItem(
                      title: item['title'],
                      value: item['index'],
                    ))
                .toList(),
            selectedValue: _currentRankIndex,
            onChanged: (value) {
              setState(() {
                _currentRankIndex = value;
                _onChangeParams();
              });
            },
            displayText: _rankList[_currentRankIndex]['title'],
            width: null,
            height: 28.h,
          ),
        ],
      ),
    );
  }
}
