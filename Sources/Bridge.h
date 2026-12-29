#include "mt.h"
#include <ApplicationServices/ApplicationServices.h>

// The SDK declares this constant as a mutable extern. Read it only on the
// startup path and expose the value to Swift, without exporting mutable state.
static inline CFStringRef _Nonnull TFTAccessibilityPromptKey(void) CF_RETURNS_NOT_RETAINED {
    return kAXTrustedCheckOptionPrompt;
}
