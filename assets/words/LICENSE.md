# Word lists and sentences

`words.tsv` and `constellations.tsv` are built by `tool/build_word_levels.py` from:

- **LEXiTRON** by NECTEC: words, Thai meanings, synonyms and antonyms.
- **wordfreq 3.1.1** by Robyn Speer (https://github.com/rspeer/wordfreq): how often each English word is used, which decides its level. Its data is under the Creative Commons Attribution-ShareAlike 4.0 licence (https://creativecommons.org/licenses/by-sa/4.0/) and includes data from Google Books Ngrams (http://books.google.com/ngrams).

The word levels in these two files are shared under the same CC BY-SA 4.0 licence. The rest of the app keeps its own licence.

`sentences.tsv` is built by `tool/build_sentences.py` from **WordNet 3.1** by Princeton University (https://wordnet.princeton.edu): the examples of its senses, chosen, tidied up and with the word marked. WordNet's licence is in `WORDNET-LICENSE.txt` and in the app under Me → Licences.
