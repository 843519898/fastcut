import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';
import 'package:flutter_module/utils/tool/resolve_cdn.dart';

// VoiceSelectDialog 是一个底部弹窗组件，用于选择人声类型
class LutSelectDialog extends StatefulWidget {
  // item 用于接收外部传入的数据，类型为 Map，必须传递
  final Map item;
  static Function? onOk;  // 添加静态onOk回调

  // 构造函数，item 为必传参数
  const LutSelectDialog({Key? key, required this.item}) : super(key: key);

  // 静态方法，用于弹出底部弹窗，并将item传递给弹窗组件
  static Future<void> show(
      BuildContext context,
      Map item,
      {required Function(dynamic) onOk}
      ) async {
    print(item); // 打印传入的item，方便调试
    LutSelectDialog.onOk = onOk;
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      constraints: BoxConstraints(maxHeight: 500.h),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      // 通过命名参数将item传递给VoiceSelectDialog
      builder: (BuildContext context) => LutSelectDialog(item: item),
    );
  }

  @override
  State<LutSelectDialog> createState() => _VoiceSelectDialogState();
}

class _VoiceSelectDialogState extends State<LutSelectDialog> {
  List LUTList = [
    {
      'name': '无滤镜',
      'id': 0,
      'value': '',
      'image': ''
    },
    {
      'name': '冷色调',
      'id': 1,
      'value': 'CalciteDragonsBlood.cube',
      'image': resolveCDN('@cdn?b2c0808ad84c')
    },
    {
      'name': '少女风',
      'id': 2,
      'value': 'CalciteManaganoan.cube',
      'image': resolveCDN('@cdn?ee7a96017bb7')
    },
    {
      'name': '暖色调',
      'id': 3,
      'value': 'Cassiterite.cube',
      'image': resolveCDN('@cdn?0bb81e9b27a7')
    },
    {
      'name': '蓝色调',
      'id': 4,
      'value': 'Celestobarite.cube',
      'image': resolveCDN('@cdn?422449bf132f')
    },
    {
      'name': '热情',
      'id': 5,
      'value': 'Chiastolite.cube',
      'image': resolveCDN('@cdn?c8f4dd7ad520')
    },
    {
      'name': '春天',
      'id': 6,
      'value': 'Chlorite.cube',
      'image': resolveCDN('@cdn?75accdcb69c5')
    },
    {
      'name': '自然',
      'id': 7,
      'value': 'Chrysoberyl.cube',
      'image': resolveCDN('@cdn?96f782ef4709')
    },
    {
      'name': '文艺',
      'id': 8,
      'value': 'Chrysocolla.cube',
      'image': resolveCDN('@cdn?670e62c233cb')
    },
    {
      'name': '复古',
      'id': 9,
      'value': 'Chrysoprase.cube',
      'image': resolveCDN('@cdn?72b553b3944d')
    },
    {
      'name': '深绿',
      'id': 10,
      'value': 'Chrysotile.cube',
      'image': resolveCDN('@cdn?e2f8348ae487')
    },
    {
      'name': '质感',
      'id': 11,
      'value': 'Cinnabar.cube',
      'image': resolveCDN('@cdn?30b08ee59901')
    },
    {
      'name': '明亮',
      'id': 12,
      'value': 'Clinoclase.cube',
      'image': resolveCDN('@cdn?f3d06519e1cf')
    },
    {
      'name': '科技',
      'id': 13,
      'value': 'Colemanite.cube',
      'image': resolveCDN('@cdn?07f8c427dee6')
    },
    {
      'name': '柔和',
      'id': 14,
      'value': 'Copper.cube',
      'image': resolveCDN('@cdn?0d01d0fdca1e')
    }
  ];
  Map selectedItem = {};


  @override
  void initState() {
    super.initState();
    setState(() {
      selectedItem = widget.item;
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.only(
        topLeft: Radius.circular(16.r),
        topRight: Radius.circular(16.r),
      ),
      child: contextWidget(),
    );
  }

  // 构建弹窗内容
  Widget contextWidget() {
    return Container(
      decoration: BoxDecoration(
          color: Color(0xFF262626)
      ),
      child: Column(
        children: [
          Container(
            height: 48.h,
            child: Stack(
              children: [
                Center(
                  child: Text('滤镜', style: TextStyle(color: Colors.white, fontSize: 16.sp, fontWeight: FontWeight.w500)),
                ),
                Positioned(
                    right: 4.w,
                    child: InkWell(
                      onTap: () {
                        LutSelectDialog.onOk?.call(selectedItem);
                        Navigator.of(context).pop();
                      },
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: Icon(
                          Icons.check,
                          color: Color(0xFFC9CDD4),
                          size: 24,
                        ),
                      ),
                    )
                )
              ],
            ),
          ),
          Container(
            height: 0.5.h,
            color: Color.fromRGBO(255, 255, 255, 0.1),
          ),
          SizedBox(height: 12.h),
          Expanded(
            child: SingleChildScrollView(
              child: Container(
                padding: EdgeInsets.only(top: 12.h),
                child: Wrap(
                  spacing: 10.w, // 水平间距
                  runSpacing: 10.h, // 垂直间距
                  children: List.generate(LUTList.length, (index) {
                    final item = LUTList[index];
                    final bool isSelected = selectedItem['id'] == item['id']; // 判断当前项是否被选中
                    // 定义边框宽度
                    final double borderWidth = 2.0.h;
                    final double imageHeight = 104.h;
                    final double imageWidth = 60.w;
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          selectedItem = item;
                        });
                      },
                      child: Column(
                        children: [
                          // 选中时显示渐变边框，未选中时为普通背景
                          Container(
                            // 外层：渐变边框（尺寸比内容大，包裹内容）
                            height: imageHeight + borderWidth * 2,
                            width: imageWidth + borderWidth * 2,
                            decoration: isSelected
                                ? BoxDecoration(
                              borderRadius: BorderRadius.circular(8.r + borderWidth),
                              gradient: LinearGradient(
                                colors: [
                                  Color(0xFF3F96FF),
                                  Color(0xFF753FFF)
                                ],
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                              ),
                            )
                                : BoxDecoration(
                              borderRadius: BorderRadius.circular(8.r + borderWidth),
                              color: Color(0xFF2C2C2E),
                            ),
                            alignment: Alignment.center, // 内容居中
                            child: index == 0 ? Container(
                                height: imageHeight,
                                width: imageWidth,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8.r),
                                  color: Color(0xFF2C2C2E),
                                ),
                                child: Center(
                                  child: Image.asset(
                                    'asset/borderImage/ban.png',
                                    width: 24.w,
                                    height: 24.h,
                                  ),
                                )
                            ) : Container(
                              // 内层：内容背景
                              height: imageHeight,
                              width: imageWidth,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8.r),
                                color: Color(0xFF2C2C2E),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8.r),
                                child: Image.network(
                                  item['image'],
                                  height: imageHeight,
                                  width: imageWidth,
                                  fit: BoxFit.cover, // 让图片填满容器
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Text(item['name'], style: TextStyle(color: isSelected ? Colors.white : Color.fromRGBO(235, 235, 245, 0.6), fontSize: 12.sp,
                              fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400))
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ),
          )
        ],
      ),
    );
  }
}
