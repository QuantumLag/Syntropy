import 'package:flutter/material.dart';
import 'package:syntropy/core/theme/app_colors.dart';

enum PriorityLevel { p1, p2, p3, p4, p5 }

class Priority {
  final PriorityLevel level;

  const Priority(this.level);

  Color get color {
    switch (level) {
      case PriorityLevel.p1:
        return AppColors.priorityP1;
      case PriorityLevel.p2:
        return AppColors.priorityP2;
      case PriorityLevel.p3:
        return AppColors.priorityP3;
      case PriorityLevel.p4:
        return AppColors.priorityP4;
      case PriorityLevel.p5:
        return AppColors.priorityP5;
    }
  }

  String get label {
    switch (level) {
      case PriorityLevel.p1:
        return "P1";
      case PriorityLevel.p2:
        return "P2";
      case PriorityLevel.p3:
        return "P3";
      case PriorityLevel.p4:
        return "P4";
      case PriorityLevel.p5:
        return "P5";
    }
  }
}
