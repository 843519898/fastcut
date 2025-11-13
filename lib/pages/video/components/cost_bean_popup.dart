import 'dart:ffi';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 蝉豆消费确认弹窗组件
/// 参考Vue版本的cost-bean-popup组件实现
class CostBeanPopup extends StatelessWidget {
  const CostBeanPopup({
    super.key,
    required this.isVisible,
    this.title = '确定生成数字人视频?',
    this.costDesc = '生成数字人预估将会消耗 97 蝉豆',
    this.confirmText = '立即生成',
    this.totalRestNum = 0,
    this.constBean = 0,
    this.remainingDownloads = 0,
    this.benefitCode = '',
    this.isSHowDownloads = true,
    this.onConfirm,
    this.onClose,
  });

  /// 是否显示弹窗
  final bool isVisible;

  /// 弹窗标题
  final String title;

  /// 消费描述文本
  final String costDesc;

  /// 确认按钮文本
  final String confirmText;

  /// 总剩余次数
  final int totalRestNum;

  /// 消费蝉豆数量
  final int constBean;

  /// 剩余下载次数
  final int remainingDownloads;

  /// 权益码
  final String benefitCode;

  /// 是否显示剩余下载次数
  final bool isSHowDownloads;

  /// 确认回调
  final VoidCallback? onConfirm;

  /// 关闭回调
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    if (!isVisible) {
      return const SizedBox.shrink();
    }

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          // 背景遮罩
          Positioned.fill(
            child: GestureDetector(
              onTap: () {}, // 阻止点击背景关闭
              child: Container(
                color: Colors.black.withOpacity(0.5),
              ),
            ),
          ),
          // 弹窗内容
          Center(
            child: Container(
              margin: EdgeInsets.symmetric(horizontal: 32.w),
              padding: EdgeInsets.fromLTRB(20.w, 16.w, 20.w, 16.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16.r),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 标题
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF111111),
                    ),
                    textAlign: TextAlign.center,
                  ),

                  SizedBox(height: 8.h),

                  // 消费描述
                  Text(
                    costDesc,
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: const Color(0xFF4E5969),
                    ),
                    textAlign: TextAlign.center,
                  ),

                  SizedBox(height: 24.h),

                  // 确认按钮
                  GestureDetector(
                    onTap: () {
                      onConfirm?.call();
                    },
                    child: Container(
                      width: 263.w,
                      height: 50.h,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8.r),
                        gradient: const LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Color(0xFF4DA8FF),
                            Color(0xFF884AFF),
                          ],
                          stops: [0.3551, 1.6531],
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            confirmText,
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                          if (totalRestNum > 0 && isSHowDownloads)
                            Text(
                              '剩余${remainingDownloads}次',
                              style: TextStyle(
                                fontSize: 10.sp,
                                color: Colors.white,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  SizedBox(height: 4.h),

                  // 取消按钮
                  GestureDetector(
                    onTap: () {
                      onClose?.call();
                    },
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16.w,
                        vertical: 8.h,
                      ),
                      child: Text(
                        '取消',
                        style: TextStyle(
                          fontSize: 16.sp,
                          color: const Color(0xFF7F7F7F),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 显示蝉豆消费确认弹窗的便捷方法
Future<bool?> showCostBeanPopup({
  required BuildContext context,
  String title = '确定生成数字人视频?',
  String costDesc = '生成数字人预估将会消耗 97 蝉豆',
  String confirmText = '立即生成',
  int totalRestNum = 0,
  int constBean = 0,
  int remainingDownloads = 0,
  String benefitCode = '',
  bool isSHowDownloads = true
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext context) {
      return CostBeanPopup(
        isVisible: true,
        title: title,
        costDesc: costDesc,
        confirmText: confirmText,
        totalRestNum: totalRestNum,
        constBean: constBean,
        remainingDownloads: remainingDownloads,
        benefitCode: benefitCode,
        isSHowDownloads: isSHowDownloads,
        onConfirm: () {
          Navigator.of(context).pop(true);
        },
        onClose: () {
          Navigator.of(context).pop(false);
        },
      );
    },
  );
}
