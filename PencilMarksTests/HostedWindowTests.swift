// The tests that put a screen in a real window. Only one window has the
// keyboard, so they run one after the other, whatever else runs meanwhile.

import Testing

/// Every suite that shows a window of its own is in an extension of this one.
@Suite(.serialized)
enum HostedWindowTests {}
