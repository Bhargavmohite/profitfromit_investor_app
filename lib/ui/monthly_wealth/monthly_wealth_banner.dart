import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// No network or animation loop on Home. Reports are fetched only when opened.
class MonthlyWealthBanner extends StatelessWidget {
  const MonthlyWealthBanner({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: Material(
        borderRadius: BorderRadius.circular(22),
        color: const Color(0xFF102B43),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF102B43), Color(0xFF1B4652)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('MONTHLY EDITION', style: GoogleFonts.poppins(
                          fontSize: 10, letterSpacing: 1.4,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFE5CB94),
                        )),
                        const SizedBox(height: 5),
                        Text('Your Wealth Story', style: GoogleFonts.poppins(
                          fontSize: 20, height: 1.2,
                          fontWeight: FontWeight.w700, color: Colors.white,
                        )),
                        const SizedBox(height: 6),
                        Text('Six insights. One monthly perspective.',
                          style: GoogleFonts.poppins(fontSize: 11,
                            color: const Color(0xFFD8E4E8))),
                        const SizedBox(height: 13),
                        Row(children: [
                          Flexible(child: Text('Explore monthly reviews',
                            style: GoogleFonts.poppins(fontSize: 12,
                              color: const Color(0xFFF1D9A7),
                              fontWeight: FontWeight.w600))),
                          const SizedBox(width: 6),
                          const Icon(Icons.arrow_forward_rounded, size: 17,
                            color: Color(0xFFF1D9A7)),
                        ]),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 65, height: 65,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFBDA477)),
                      color: Colors.white.withValues(alpha: .07),
                    ),
                    child: const Icon(Icons.auto_stories_rounded,
                      color: Color(0xFFF1D9A7), size: 30),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
