package com.jobs.im

import androidx.compose.material3.Typography
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp

private val materialTypography = Typography()

internal val jobsIMTypography = materialTypography.copy(
    headlineLarge = materialTypography.headlineLarge.copy(
        fontSize = 30.sp,
        lineHeight = 39.sp,
        fontWeight = FontWeight.SemiBold,
        letterSpacing = (-0.3).sp,
    ),
    headlineMedium = materialTypography.headlineMedium.copy(
        fontSize = 25.sp,
        lineHeight = 33.sp,
        fontWeight = FontWeight.SemiBold,
        letterSpacing = (-0.2).sp,
    ),
    titleLarge = materialTypography.titleLarge.copy(
        fontSize = 20.sp,
        lineHeight = 27.sp,
        fontWeight = FontWeight.SemiBold,
    ),
    titleMedium = materialTypography.titleMedium.copy(
        fontWeight = FontWeight.Medium,
        letterSpacing = 0.sp,
    ),
    bodyLarge = materialTypography.bodyLarge.copy(lineHeight = 25.sp, letterSpacing = 0.1.sp),
    bodyMedium = materialTypography.bodyMedium.copy(lineHeight = 22.sp, letterSpacing = 0.1.sp),
    bodySmall = materialTypography.bodySmall.copy(fontSize = 13.sp, lineHeight = 20.sp),
    labelLarge = materialTypography.labelLarge.copy(letterSpacing = 0.sp),
    labelMedium = materialTypography.labelMedium.copy(lineHeight = 18.sp, letterSpacing = 0.1.sp),
    labelSmall = materialTypography.labelSmall.copy(fontSize = 12.sp, lineHeight = 18.sp),
)
