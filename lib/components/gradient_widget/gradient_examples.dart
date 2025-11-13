import 'package:flutter/material.dart';
import 'gradient_widget.dart';
import 'gradient_presets.dart';

/// 渐变组件使用示例
class GradientExamples extends StatelessWidget {
  const GradientExamples({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('渐变组件示例')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 渐变文字示例
            _buildSection('渐变文字示例', [
              GradientWidget(
                text: '蓝紫渐变文字',
                colors: GradientPresets.bluePurple,
                isGradientText: true,
                textStyle: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              GradientWidget(
                text: '彩虹渐变文字',
                colors: GradientPresets.rainbow,
                isGradientText: true,
                gradientType: GradientType.linear,
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                textStyle: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ]),

            const SizedBox(height: 30),

            // 渐变背景示例
            _buildSection('渐变背景示例', [
              GradientWidget(
                colors: GradientPresets.sunset,
                width: double.infinity,
                height: 100,
                borderRadius: BorderRadius.circular(12),
                child: const Center(
                  child: Text(
                    '日落渐变背景',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 15),
              Row(
                children: [
                  Expanded(
                    child: GradientWidget(
                      colors: GradientPresets.ocean,
                      height: 80,
                      borderRadius: BorderRadius.circular(8),
                      child: const Center(
                        child: Icon(
                          Icons.water_drop,
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GradientWidget(
                      colors: GradientPresets.forest,
                      height: 80,
                      borderRadius: BorderRadius.circular(8),
                      child: const Center(
                        child: Icon(
                          Icons.forest,
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ]),

            const SizedBox(height: 30),

            // 径向渐变示例
            _buildSection('径向渐变示例', [
              GradientWidget(
                colors: GradientPresets.pinkPurple,
                gradientType: GradientType.radial,
                width: double.infinity,
                height: 120,
                borderRadius: BorderRadius.circular(16),
                child: const Center(
                  child: Text(
                    '径向渐变',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ]),

            const SizedBox(height: 30),

            // 扫描渐变示例
            _buildSection('扫描渐变示例', [
              GradientWidget(
                colors: GradientPresets.rainbow,
                gradientType: GradientType.sweep,
                width: 150,
                height: 150,
                borderRadius: BorderRadius.circular(75),
                child: const Center(
                  child: Icon(
                    Icons.palette,
                    color: Colors.white,
                    size: 40,
                  ),
                ),
              ),
            ]),

            const SizedBox(height: 30),

            // 按钮样式示例
            _buildSection('渐变按钮示例', [
              GradientWidget(
                colors: GradientPresets.bluePurple,
                borderRadius: BorderRadius.circular(25),
                boxShadow: [
                  BoxShadow(
                    color: GradientPresets.bluePurple.first.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(25),
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('渐变按钮被点击了！')),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 12,
                      ),
                      child: const Text(
                        '渐变按钮',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 12),
        ...children,
      ],
    );
  }
}
