// Embedded ZCJIT payload files (payload 1.0.2,
// StikJIT 2.0.1). Extracted from
// ZCJIT.framework.zip, zip sha256
// aa47b95546e57986455fc592ffff5fd1394ce53f38b2d63f
// 94c7c50b5ebd24ca (LCTweaks ZCJIT/version.json).
// Paths relative to work/payload (build.sh cwd).
    .section __TEXT,__const
    .globl _lcstikjit_zcjit_bin
    .globl _lcstikjit_zcjit_bin_end
    .globl _lcstikjit_zcjit_info
    .globl _lcstikjit_zcjit_info_end
    .globl _lcstikjit_stikjit_bin
    .globl _lcstikjit_stikjit_bin_end
    .globl _lcstikjit_stikjit_info
    .globl _lcstikjit_stikjit_info_end
    .globl _lcstikjit_universal_js
    .globl _lcstikjit_universal_js_end
    .globl _lcstikjit_legacy_js
    .globl _lcstikjit_legacy_js_end
    .p2align 4
_lcstikjit_zcjit_bin:
    .incbin "ZCJIT.framework/ZCJIT"
_lcstikjit_zcjit_bin_end:
    .p2align 4
_lcstikjit_zcjit_info:
    .incbin "ZCJIT.framework/Info.plist"
_lcstikjit_zcjit_info_end:
    .p2align 4
_lcstikjit_stikjit_bin:
    .incbin "ZCJIT.framework/Frameworks/StikJIT.framework/StikJIT"
_lcstikjit_stikjit_bin_end:
    .p2align 4
_lcstikjit_stikjit_info:
    .incbin "ZCJIT.framework/Frameworks/StikJIT.framework/Info.plist"
_lcstikjit_stikjit_info_end:
    .p2align 4
_lcstikjit_universal_js:
    .incbin "ZCJIT.framework/Frameworks/StikJIT.framework/universal.js"
_lcstikjit_universal_js_end:
    .p2align 4
_lcstikjit_legacy_js:
    .incbin "ZCJIT.framework/Frameworks/StikJIT.framework/legacy.js"
_lcstikjit_legacy_js_end:
