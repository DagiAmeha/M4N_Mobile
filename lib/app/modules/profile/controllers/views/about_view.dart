import 'package:flutter/material.dart';
import '../../../../core/theme/sanctuary.dart';
import '../../../../core/theme/typography.dart';
import '../../../../widgets/sanctuary_components.dart';
import '../../../../core/branding.dart';

class AboutView extends StatelessWidget {
  const AboutView({super.key});

  static const _history = [
    [
      'የተልዕኮ ለትውልድ ቤተ ክርስቲያን እንደ ተቋም ከመዋቀሩ በፊት የተጠነሰሰው የዛሬ 32 ዓመት ራዕዩን በተቀበለው አንድ የ19 ዓመት ወጣት የብሔራዊ ቡድን ጠረዼዛ ቴኒስ ተጫዋች፣ የዛሬው ',
      'ሐዋርያ ዶ/ር ዘላለም ጌታቸው',
      '፣ እዚሁ አዲስ አበባ ውስጥ አውቶቡስ ተራ አካባቢ ነበር፡፡ ራዕዩ የተገለጠበት ሚሽን ፎር ኔሽን (MISSION FOR NATION) የሚለው የመጀመሪያ ድምጽ፣ በወቅቱ ቃል በቃል ተልዕኮ ለትውልድ የሚል ተቀራራቢ ፍቺ ተሰጥቶታል፡፡',
    ],
    [
      'ሐዋርያ ዶ/ር ዘላለም ጌታቸው በአሁኑ ሰዓት የአንድ ሚስት ባል እና የሶስት ልጆች አባት ሲሆን፣ አገልጋይ የሆኑ አንድ ወንድም እና ሶስት እህቶች አሉት፡፡ በአሁኑ ወቅት የኢትዮጵያ ወንጌል አማኞች አብያተ ክርስቲያናት ካውንስል (ECGBC) የሥራ አስፈፃሚ አባል እና የወቅቱ የኢትዮጵያ ቪዥነሪ አብያተ ክርስቲያናት ሕብረት (EVCF) ፕሬዝዳንት ነው፡፡',
    ],
    [
      'ተልዕኮ ለትውልድ ቤተ ክርስቲያን ከላይ በተጠቀሰው አካባቢ በሚገኝ የሐዋርያው ወላጆች ምግብ ማብሰያ ኩሽና ውስጥ ቁጥራቸው ከስድስት የማይበልጡ ወጣቶችን በማስተማር የዛሬ 30 ዓመት በይፋ ተጀመረ፡፡ እጅግ ፈታኝ የሆኑ የጅማሮ ዓመታቱን ገፍቶ በ1995 ዓ.ም የወቅቱ ሕጋዊ ፈቃድ ሰጪ ከሆነው የኢፌዲሪ ፍትሕ ሚኒስቴር ',
      '912ኛ ሆኖ በመመዝገብ',
      ' ሕጋዊ ፈቃድ እና እውቅና አገኘ፡፡',
    ],
  ];

  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    return ScreenScaffold(
      'About',
      children: [
        Text(AppBrand.ministry, style: t.heading(AppBrand.ministry)),
        const SizedBox(height: 12),
        for (final parts in _history)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: AppParagraph.maxWidth(
                    context,
                    parts.first,
                    AppTextRole.body.fontSize,
                  ),
                ),
                child: Text.rich(
                  TextSpan(
                    children: [
                      for (final (index, text) in parts.indexed)
                        TextSpan(
                          text: text,
                          style: index == 1
                              ? const TextStyle(fontWeight: FontWeight.w600)
                              : null,
                        ),
                    ],
                  ),
                  style: t.body(parts.first),
                  textAlign: TextAlign.start,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
