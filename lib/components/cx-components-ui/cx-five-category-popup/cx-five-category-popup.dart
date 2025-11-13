import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../utils/tool/resolve_cdn.dart';
import 'dart:convert';
import '../../../pages/home/components/custom_dropdown.dart';
import '../../gradient_widget/gradient_widget.dart';

/// 五级分类选择弹窗组件
/// 支持多级分类选择，带有平滑的弹出动画效果
class CxFiveCategoryPopup extends StatefulWidget {
  /// 上下文
  ///
  final BuildContext context;

  /// 分类数据列表
  final List<Map<String, dynamic>> categoryList;

  /// 分类选择回调
  final Function(List<dynamic>)? onCategorySelected;

  /// 是否支持四级分类
  final bool supportFourthLevel;

  const CxFiveCategoryPopup({
    Key? key,
    required this.context,
    required this.categoryList,
    this.onCategorySelected,
    this.supportFourthLevel = true,
  }) : super(key: key);

  @override
  State<CxFiveCategoryPopup> createState() => CxFiveCategoryPopupState();
}

class CxFiveCategoryPopupState extends State<CxFiveCategoryPopup>
    with TickerProviderStateMixin {
  /// 显示分类选择弹窗
  /// [context] 上下文
  /// [categoryList] 分类数据列表
  /// [onCategorySelected] 分类选择回调
  /// [supportFourthLevel] 是否支持四级分类
  static void show({
    required BuildContext context,
    required List<Map<String, dynamic>> categoryList,
    Function(List<dynamic>)? onCategorySelected,
    bool supportFourthLevel = true,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (BuildContext context) {
        return CxFiveCategoryPopup(
          context: context,
          categoryList: categoryList,
          onCategorySelected: onCategorySelected,
          supportFourthLevel: supportFourthLevel,
        );
      },
    );
  }

  // 动画控制器
  late AnimationController _animationController;
  late Animation<double> _slideAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _initializeAnimation();
    _initializeData();
  }

  /// 初始化动画
  void _initializeAnimation() {
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _slideAnimation = Tween<double>(
      begin: 1.0,
      end: 0.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    ));

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOut,
    ));

    // 启动动画
    _animationController.forward();
  }

  /// 初始化数据
  void _initializeData() {
    firstLevelList = widget.categoryList;
    selectedCategoryList = [];
    currentCategoryList = widget.categoryList;
    typeList = [];
    selectCategoryList = [];
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  // 状态变量
  List<dynamic> selectedCategoryList = [];
  List<dynamic> firstLevelList = [];
  List<dynamic> currentCategoryList = [];
  StateSetter? _modalSetState;
  List<Map<String, dynamic>> typeList = [];
  List<dynamic> selectCategoryList = [];

  /// 进入下一级分类
  /// [item] 选中的分类项
  void _nextCategory(Map<String, dynamic> item) {
    // 深拷贝当前分类列表，用于返回上级时恢复
    List<dynamic> deepCopy = json.decode(json.encode(currentCategoryList));

    // 如果不支持四级类目且当前已经是三级类目，则不允许继续下级
    if (!widget.supportFourthLevel && typeList.length >= 2) {
      return;
    }

    _modalSetState?.call(() {
      // 添加当前选择到类型列表
      typeList = [
        ...typeList,
        {
          ...item,
          'fatherCategoryList': deepCopy, // 保存父级分类列表
        }
      ];
      // 更新当前显示的分类列表为子分类
      currentCategoryList = item['sub_categories'] ?? [];
    });
  }

  /// 选择分类层级标签
  /// [index] 层级索引，-1表示当前层级
  void _onSelectType(int index) {
    if (index == -1) {
      return; // 当前层级不需要处理
    }
    _modalSetState?.call(() {
      // 恢复到指定层级的父级分类列表
      currentCategoryList = typeList[index]['fatherCategoryList'];
      // 移除指定层级之后的所有层级
      typeList.removeRange(index, typeList.length);
    });
  }

  /// 选择分类项（添加到已选列表）
  /// [item] 分类项数据
  void _onSelectBox(Map<String, dynamic> item) {
    // 如果已选择相同的分类，则不重复添加
    if (selectCategoryList.isNotEmpty) {
      String lastSelectedName = selectCategoryList.last['cat_name'] ?? '';
      if (lastSelectedName == (item['cat_name'] ?? '')) {
        return;
      }
    }

    _modalSetState?.call(() {
      // 深拷贝当前类型列表
      List<dynamic> typeListCopy =
          typeList.map((type) => Map<String, dynamic>.from(type)).toList();
      // 更新已选择的分类列表
      selectCategoryList = [...typeListCopy, item];
    });
  }

  /// 判断分类项是否应该高亮显示
  /// [item] 分类项数据
  bool isSelectColor(Map<String, dynamic> item) {
    if (selectCategoryList.isEmpty ||
        typeList.length >= selectCategoryList.length) {
      return false;
    }

    String selectedName = selectCategoryList[typeList.length]['cat_name'] ?? '';
    String itemName = item['cat_name'] ?? '';
    return selectedName == itemName;
  }

  /// 判断分类项是否被选中（显示勾选状态）
  /// [item] 分类项数据
  bool _isCheckFunc(Map<String, dynamic> item) {
    if (selectCategoryList.isEmpty) {
      return false;
    }

    String lastSelectedName = selectCategoryList.last['cat_name'] ?? '';
    String itemName = item['cat_name'] ?? '';
    return lastSelectedName == itemName;
  }

  /// 获取已选择分类的显示文本
  String _isSelectText() {
    if (selectCategoryList.isEmpty) {
      return '';
    }
    return selectCategoryList.last['cat_name'] ?? '';
  }

  /// 重置所有选择
  void _onResetList() {
    _modalSetState?.call(() {
      selectCategoryList = [];
      typeList = [];
      currentCategoryList = widget.categoryList;
    });
  }

  /// 显示分类选择弹窗（向后兼容方法）
  Future<void> showCategoryBottomSheet() async {
    // 关闭所有打开的下拉菜单
    DropdownManager().closeAllDropdowns();

    // 重置状态
    currentCategoryList = List.from(widget.categoryList);
    typeList = [];
    selectCategoryList = [];

    // 显示底部弹窗
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return AnimatedBuilder(
          animation: _animationController,
          builder: (context, child) {
            return Container(
              height: 600.h,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(20.r),
                  topRight: Radius.circular(20.r),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                    offset: Offset(0, -2),
                  ),
                ],
              ),
              child: StatefulBuilder(
                builder: (BuildContext context, StateSetter setModalState) {
                  _modalSetState = setModalState;
                  return buildCategoryListItems();
                },
              ),
            );
          },
        );
      },
    );

    // 启动动画
    _animationController.forward();
  }

  /// 构建分类列表主体内容
  Widget buildCategoryListItems() {
    return Stack(
      children: [
        Container(
          padding: EdgeInsets.symmetric(vertical: 8.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHeader(),
              _buildCategoryTabs(),
              _buildCategoryList(),
              SizedBox(height: 110.h), // 为底部按钮预留空间
            ],
          ),
        ),
        _buildFooter(),
      ],
    );
  }

  /// 构建弹窗头部
  Widget _buildHeader() {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 12.w),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '商品类目',
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
              color: Color(0xFF333333),
            ),
          ),
          GestureDetector(
            onTap: () => _closePopup(),
            child: Icon(Icons.close, size: 20.w, color: Color(0xFF999999)),
          ),
        ],
      ),
    );
  }

  /// 关闭弹窗
  void _closePopup() {
    Navigator.pop(context);
  }

  /// 构建分类标签页
  Widget _buildCategoryTabs() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(top: 8.h),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Color.fromRGBO(242, 242, 242, 1),
            width: 1,
          ),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            // 显示已选择的分类层级
            ...List.generate(
              typeList.length,
              (index) => _buildTypeInput(index),
            ),
            // 显示当前选择层级
            _buildTypeInput(-1)
          ],
        ),
      ),
    );
  }

  /// 构建分类列表
  Widget _buildCategoryList() {
    return Container(
      height: 450.h,
      constraints: BoxConstraints(maxHeight: 450.h),
      child: ListView(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: currentCategoryList
                .map((item) => _buildCategoryItem(item))
                .toList(),
          ),
        ],
      ),
    );
  }

  /// 构建单个分类项
  Widget _buildCategoryItem(Map<String, dynamic> item) {
    return Container(
      height: 40.h,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // 左侧：选择框和分类名称
          GestureDetector(
            onTap: () => _onSelectBox(item),
            child: Row(
              children: [
                _buildCheckbox(item),
                SizedBox(width: 8.w),
                Text(
                  item['cat_name'] ?? '',
                  style: TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 14.sp,
                  ),
                ),
              ],
            ),
          ),
          // 右侧：下级分类箭头（如果有子分类）
          if (_hasSubCategories(item))
            GestureDetector(
              onTap: () => _nextCategory(item),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w),
                child: Row(
                  children: [
                    Text(
                      item['sub_categories']?.length > 0 ? '下级' : '',
                      style: TextStyle(
                        color: Color(0xFF999999),
                        fontSize: 14.sp,
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Image.network(
                      'https://cdn-static.chanmama.com/sub-module/static-file/2/d/d921a02333',
                      width: 5.w,
                      height: 8.h,
                    ),
                    SizedBox(width: 12.w),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 构建选择框
  Widget _buildCheckbox(Map<String, dynamic> item) {
    bool isChecked = _isCheckFunc(item);

    if (isChecked) {
      return Container(
        width: 18.w,
        height: 18.h,
        margin: EdgeInsets.only(left: 12.w),
        child: GradientWidget(
          colors: [
            Color(0xFF4DA8FF), // #4DA8FF 0%
            Color(0xFF884AFF), // #884AFF 100%
          ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          borderRadius: BorderRadius.circular(40),
          child: Center(
            child: Icon(
              Icons.check,
              color: Colors.white,
              size: 14,
            ),
          ),
        ),
      );
    } else {
      return Container(
        width: 18.w,
        height: 18.h,
        margin: EdgeInsets.only(left: 12.w),
        decoration: BoxDecoration(
          border: Border.all(
            width: 1,
            color: Color(0xFF999999),
          ),
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(40),
        ),
      );
    }
  }

  /// 检查是否有子分类
  bool _hasSubCategories(Map<String, dynamic> item) {
    // 如果不支持四级分类且当前已经是三级分类，则不显示下级
    if (!widget.supportFourthLevel && typeList.length >= 2) {
      return false;
    }
    return item['sub_categories'] != null &&
        (item['sub_categories'] as List).isNotEmpty;
  }

  /// 构建底部操作区域
  Widget _buildFooter() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: EdgeInsets.only(
          left: 12.w,
          right: 12.w,
          top: 12.h,
          bottom: MediaQuery.of(context).padding.bottom + 12.h,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Color(0xFFEEEEEE),
              blurRadius: 4,
              offset: Offset(0, -2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildSelectedInfo(),
            SizedBox(height: 12.h),
            SafeArea(
              top: false,
              bottom: true,
              child: _buildActionButtons(),
            )
          ],
        ),
      ),
    );
  }

  /// 构建已选择信息
  Widget _buildSelectedInfo() {
    return Row(
      children: [
        Text(
          '已选:',
          style: TextStyle(
            color: Color(0xFFbabbbc),
            fontSize: 12.sp,
          ),
        ),
        SizedBox(width: 4.w),
        Text(
          _isSelectText(),
          style: TextStyle(
            color: Color(0xFF333333),
            fontSize: 12.sp,
          ),
        ),
      ],
    );
  }

  /// 构建操作按钮
  Widget _buildActionButtons() {
    return Row(
      children: [
        // 重置按钮
        Expanded(
          child: GestureDetector(
            onTap: () => _onResetList(),
            child: Container(
              height: 40.h,
              decoration: BoxDecoration(
                color: Color(0xFFF2F3F5),
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Center(
                child: Text(
                  '重置',
                  style: TextStyle(
                    color: Color(0xFF4E5969),
                    fontSize: 14.sp,
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(width: 8.w),
        // 确定按钮
        Expanded(
          child: GestureDetector(
            onTap: () => _confirmSelection(),
            child: Container(
              height: 40.h,
              decoration: BoxDecoration(
                color: Color(0xFF22262C),
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Center(
                child: Text(
                  '确定',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14.sp,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 确认选择
  void _confirmSelection() {
    Navigator.pop(context);
    widget.onCategorySelected?.call(selectCategoryList);
  }

  /// 构建分类层级标签
  /// [index] 分类层级索引，-1表示当前选择层级
  Widget _buildTypeInput(int index) {
    bool isCurrentLevel = index == -1;
    String displayText =
        isCurrentLevel ? _getCurrentLevelName() : typeList[index]['cat_name'];

    return GestureDetector(
      onTap: () => _onSelectType(index),
      child: Container(
        padding: EdgeInsets.only(left: 12.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Text(
                  displayText,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.black,
                  ),
                ),
                SizedBox(width: 8.w),
                // 非当前层级显示箭头
                if (!isCurrentLevel)
                  Image.network(
                    resolveCDN('@cdn?2dd921a02333'),
                    width: 5.w,
                    height: 8.h,
                  ),
              ],
            ),
            // 当前层级显示渐变指示器
            isCurrentLevel
                ? GradientWidget(
                    colors: [
                      Color(0xFF4DA8FF), // #4DA8FF 0%
                      Color(0xFF884AFF), // #884AFF 100%
                    ],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    width: 30.w,
                    height: 4.h,
                    margin: EdgeInsets.only(top: 8.h),
                    borderRadius: BorderRadius.circular(4),
                    child: Container(),
                  )
                : Container(
                    width: 30.w,
                    height: 4.h,
                    margin: EdgeInsets.only(top: 8.h),
                    color: Colors.transparent,
                  )
          ],
        ),
      ),
    );
  }

  /// 获取当前选择层级的名称
  String _getCurrentLevelName() {
    switch (typeList.length) {
      case 0:
        return '一级类目';
      case 1:
        return '二级类目';
      case 2:
        return '三级类目';
      case 3:
        return '四级类目';
      case 4:
        return '五级类目';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    // 返回空的SizedBox，避免在Row中占用空间
    // 弹窗通过showModalBottomSheet显示
    return const SizedBox.shrink();
  }
}
