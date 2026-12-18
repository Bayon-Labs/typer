# The iOS Phrase is plain text, not Marked text

iOS tells a third-party keyboard nothing when the user taps or selects inside Marked text. No `textDidChange` or `selectionDidChange` arrives, `documentContextBeforeInput` and `documentContextAfterInput` leave the marked text out wherever the caret sits inside it, and `selectedText` stays nil. With the Phrase as Marked text, a tap or a selection inside it could not be followed (#198, #202). So since #203 the iOS Keyboard types the Phrase as plain text. The host then reports every tap and selection with the text around the caret, and the Composer finds the caret or the selection inside the Phrase and edits there. The Phrase loses its underline; the Suggestion bar is what shows that a Phrase is open. A host that reports no context at all still gets Marked text for that Phrase, since there the Composer could not find the Phrase again.

Checked in the iOS 27.3 simulator in Messages, Reminders and a Safari web textarea, with Khmer committed before the Phrase. Not yet checked on a real iPhone.

## Considered Options

- Keep Marked text and move the caret only with the space-bar trackpad (#202): the underline stays, but a tap or a selection in the field stays unseen.
- Keep Marked text and edit the Phrase in the keyboard's bar: the underline stays, but the edits happen in the keyboard, not where the user taps.

## Consequences

- Hosts see the Latin letters as typed, as with any plain text: a search field searches them as the user types.
- The Composer must ignore the host's late echoes of its own bursts of edits (Safari sends them after a commit). It does so by remembering the states those bursts went through for a second.
- A selection inside the Phrase is removed by typing over it with one of its letters and deleting that letter. A delete of a selected word lets the host take a space next to it too (smart delete), and a caret move to collapse the selection first can reach Safari after the delete.
- A single tap in iOS text snaps to a word edge; a spot inside a word is reached by dragging the caret or with the space-bar trackpad.
- Safari does not report Select All. A delete then still clears the field, and the Composer resets on the next key because the field is empty.
- Android keeps Marked text; its editor reports the composing span, so taps inside the Phrase were already visible there.
