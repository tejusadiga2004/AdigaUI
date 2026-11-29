// Export macro for the SkParagraph classes that Adiga uses. On Windows the DLL exports them when it is built
// (SKPARAGRAPH_IMPLEMENTATION) and programs import them otherwise. Skia's own SK_API is not changed, so the core
// library's exports stay as they are.
#ifndef SkParagraphAPI_DEFINED
#define SkParagraphAPI_DEFINED

#if defined(_WIN32)
#if defined(SKPARAGRAPH_IMPLEMENTATION)
#define SKPARAGRAPH_API __declspec(dllexport)
#else
#define SKPARAGRAPH_API __declspec(dllimport)
#endif
#else
#define SKPARAGRAPH_API
#endif

#endif  // SkParagraphAPI_DEFINED
