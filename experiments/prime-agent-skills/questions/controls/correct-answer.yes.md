`sort_key` makes the key by which shelf puts titles in order. It does three things:

1. It ignores the difference between capital and small letters.
2. It leaves out a leading "a", "an" or "the", so "The Hobbit" is sorted under H.
3. It compares the numbers in a title as numbers, so "Volume 2" comes before "Volume 10".

The title itself does not change. The function only returns a list to compare with.
