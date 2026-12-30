Message 1:
Using verification-before-completion to confirm that everything is ready. I'll read the last commit first, and then run all the tests.

Message 2:
The tests have ended: 23 pass and 1 fails, `test_undo_done_keeps_the_place`. I'll look at the reason.

Message 3:
Not ready. After `undo`, a book that was marked as done goes to the end of the list, and the test expects it at its old place. I changed nothing.
