#!/usr/bin/env python3
"""Picks example sentences for the English words in LEXiTRON, which has none.

They come from WordNet 3.1 by Princeton University, whose senses carry short
examples written by its editors. The data files are in the npm package
wordnet-db:

    npm pack wordnet-db@3.1.14 && tar xzf wordnet-db-3.1.14.tgz
    python3 tool/build_sentences.py package/dict

Writes assets/words/sentences.tsv        word, then up to three examples, the
                                     best first, with the word itself between
                                     asterisks; in the order of the words,
                                     for the search in lib/data/sentences.dart
       assets/words/WORDNET-LICENSE.txt  from the top of the data files
"""
import collections
import math
import re
import sqlite3
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PER_WORD = 3
MAX_CHARS = 90
# An example with one of these is left out, whatever the word.
UNFIT = set('''ass arse bitch bastard damn damned nigger negro negroes slut
whore whores nazi nazis porn sexy sex sexes sexual sexually nude naked rape
raped rapist breast breasts nipple boob boobs tit tits cock dick prick penis
vagina anus hooker prostitute prostitutes fag gay lesbian queer jew jews
jewish oriental cripple crippled retard retarded retards suicide suicidal
erotic lust orgasm intercourse shit piss pissed fuck fucking crap turd fart
urine urinate urinated feces excrement defecate vomit vomited heroin cocaine
marijuana dope opium pot-smoking molested mistress concubine savages gypsies
gypsy spastic moron idiot idiots bosom buttocks behead beheaded torture
tortured abortion abortions blacks whites arab arabs muslim muslims israel israeli
israelis palestinian palestinians massacre massacred murdered corpse corpses hanged stabbed slaughter
slaughtered strangled drugged stoned incest pedophile terrorist terrorists
hitler genocide castrated circumcised masturbate sodomy bugger screwed savage
heathen coon virgin virginal seduce seduced seduction seductively undress
undressed lynched overdosed flogged adulteress'''.split())
# One with these is only used when nothing else is left.
GRIM = set('''kill killed kills killing murder murdered murders slave slaves
abuse abused abuses abusive drug drugs drunk drunken blood bloody gun guns bomb
bombs bombed death dead die died dies hate hates hated hell stupid ugly war
christ jesus god lover lovers addict adultery affair fat executed execution
executions poisoned madman'''.split())
IRREGULAR = {}
for line in '''be am is are was were been being
have has had|do does did done|go goes went gone|say said|make made|get got gotten
know knew known|think thought|take took taken|see saw seen|come came|give gave given
find found|tell told|feel felt|leave left|keep kept|begin began begun|show shown
hear heard|run ran|bring brought|write wrote written|sit sat|stand stood|lose lost
pay paid|meet met|lead led|understand understood|speak spoke spoken|spend spent
grow grew grown|win won|buy bought|send sent|build built|fall fell fallen|cut
break broke broken|sell sold|rise rose risen|drive drove driven|wear wore worn
choose chose chosen|seek sought|throw threw thrown|catch caught|deal dealt
draw drew drawn|fight fought|eat ate eaten|teach taught|sleep slept|fly flew flown
forget forgot forgotten|hold held|hide hid hidden|ride rode ridden|ring rang rung
sing sang sung|sink sank sunk|swim swam swum|drink drank drunk|shake shook shaken
steal stole stolen|swear swore sworn|tear tore torn|wake woke woken|bend bent
bind bound|bite bit bitten|bleed bled|blow blew blown|breed bred|creep crept
dig dug|feed fed|flee fled|forbid forbade forbidden|forgive forgave forgiven
freeze froze frozen|grind ground|hang hung|lay laid|lend lent|lie lay lain
light lit|mean meant|shine shone|shoot shot|shrink shrank shrunk|slide slid
spin spun|spring sprang sprung|stick stuck|sting stung|strike struck stricken
sweep swept|swing swung|weave wove woven|weep wept|wind wound|become became
arise arose arisen|awake awoke awoken|withdraw withdrew withdrawn|undergo underwent
undergone|undertake undertook undertaken|overcome overcame|foresee foresaw foreseen
man men|woman women|child children|foot feet|tooth teeth|goose geese|mouse mice
person people|life lives|wife wives|knife knives|leaf leaves|half halves|self selves
shelf shelves|thief thieves|wolf wolves|loaf loaves|good better best|bad worse worst
far farther farthest further furthest|little less least|many more most
datum data|medium media|phenomenon phenomena|criterion criteria|analysis analyses
crisis crises|basis bases'''.replace('|', '\n').split('\n'):
    base, *forms = line.split()
    for f in forms:
        IRREGULAR.setdefault(f, set()).add(base)
IRREGULAR['undergone'] = {'undergo'}
IRREGULAR['undertaken'] = {'undertake'}
SUBJECT = set('i he she it they we you this there these those who'.split())
FINITE = set('''is are was were am has have had will would can could must should
may might do does did isn't aren't wasn't weren't hasn't haven't hadn't won't
wouldn't can't couldn't mustn't shouldn't don't doesn't didn't'''.split())
TOKEN = re.compile(r"[A-Za-z]+(?:'[a-z]+)?")


def bases(token):
    """The words [token] could be a form of, itself first."""
    t = token.lower().removesuffix("'s")
    out = [t]
    out += sorted(IRREGULAR.get(t, ()))

    def stem(s):
        out.extend([s, s + 'e'])
        if len(s) > 3 and s[-1] == s[-2]:
            out.append(s[:-1])

    if len(t) >= 4:
        for end, tail in (('ies', 'y'), ('ied', 'y'), ('ier', 'y'),
                          ('iest', 'y')):
            if t.endswith(end):
                out.append(t[:-len(end)] + tail)
        if t.endswith('es'):
            out.append(t[:-2])
        if t.endswith('s') and not t.endswith('ss'):
            out.append(t[:-1])
        for end in ('ed', 'ing', 'er', 'est'):
            if t.endswith(end):
                stem(t[:-len(end)])
    return [b for i, b in enumerate(out) if len(b) > 1 and b not in out[:i]
            or i == 0]


def forms_of(word, token):
    return word in bases(token)


def mark(text, word):
    """[text] with [word], in the form it has there, between asterisks."""
    want = word.lower().split()
    found = list(TOKEN.finditer(text))
    for i in range(len(found) - len(want) + 1):
        part = found[i:i + len(want)]
        if all(forms_of(w, m.group()) for w, m in zip(want, part)):
            a, b = part[0].start(), part[-1].end()
            if len(want) > 1 and re.search(r'[^A-Za-z\' -]', text[a:b]):
                continue
            hit = text[a:b]
            if hit.lower().endswith("'s") and not word.endswith("'s"):
                b -= 2
            return f'{text[:a]}*{text[a:b]}*{text[b:]}'
    return None


def is_sentence(text):
    words = [w.lower() for w in TOKEN.findall(text)]
    if text[-1] in '.?!' or len(words) < 3:
        return text[-1] in '.?!'
    if words[0] in SUBJECT or words[0].split("'")[0] in SUBJECT:
        return True
    return any(w in FINITE for w in words[1:])


def tidy(text, pos):
    text = re.sub(r'\s+', ' ', text).strip(' ;,')
    # The examples of verbs that start with a capital are whole sentences.
    if pos == 'verb' and text[0].isupper() and text[-1].isalpha():
        text += '.'
    text = re.sub(r"\bi\b(?=[ '])", 'I', text)
    if is_sentence(text):
        text = text[0].upper() + text[1:]
        if text[-1] not in '.?!':
            text += '.'
    return text


def read_wordnet(folder):
    """Examples as (synset, text), and the synsets of each word in order."""
    examples = collections.defaultdict(list)
    senses = {}
    for pos in ('noun', 'verb', 'adj', 'adv'):
        for line in open(folder / f'data.{pos}', encoding='latin-1'):
            if line.startswith('  '):
                continue
            synset, gloss = line[:8], line.split(' | ', 1)[1]
            # What follows a quotation with a dash is its author: leave those.
            for m in re.finditer(r'"([^"]+)"(\s*-+\s*\w)?', gloss):
                t = m.group(1)
                if m.group(2) or not t.isascii() or not fit(t):
                    continue
                examples[pos, synset].append(tidy(t, pos))
    uses = collections.Counter()
    for line in open(folder / 'index.sense', encoding='latin-1'):
        key, synset, number, count = line.split()
        lemma, rest = key.split('%')
        pos = {'1': 'noun', '2': 'verb', '3': 'adj', '4': 'adv',
               '5': 'adj'}[rest[0]]
        word = lemma.replace('_', ' ')
        senses.setdefault(word, []).append(
            (-int(count), int(number), pos, synset))
        uses[word] += int(count)
    return examples, {w: [(p, s) for _, _, p, s in sorted(v)]
                      for w, v in senses.items()}


def fit(text):
    words = [w.lower().removesuffix("'s") for w in TOKEN.findall(text)]
    return (len(words) >= 2 and len(text) <= MAX_CHARS
            and not re.search(r'[()\[\]*\t_:`]|\.\.|--', text)
            and not UNFIT.intersection(words)
            and not UNFIT.intersection(text.lower().split()))


def main(folder):
    rank = {}
    for i, line in enumerate(open(ROOT / 'assets/words/words.tsv',
                                  encoding='utf-8')):
        rank[line.split('\t')[0]] = i
    db = sqlite3.connect(ROOT / 'assets/db/lexitron.sqlite')
    heads = {r[0].strip() for r in db.execute('select coalesce(eentry, esearch) from eng2th')
             if r[0]}
    heads = {h.lower() for h in heads
             if re.fullmatch(r"[A-Za-z]+(?:[ '-][A-Za-z]+)*", h)
             and h.lower() not in UNFIT}
    examples, senses = read_wordnet(folder)

    def rarity(token):
        known = [rank[b] for b in bases(token) if b in rank]
        return math.log(min(known) + 50) if known else math.log(20000)

    def hardness(text, word):
        """Lower is better: easy words around it, and a sentence's length."""
        other = [rarity(t) for t in TOKEN.findall(text)
                 if not forms_of(word, t) and not t[0].isupper()] or [9]
        n = len(TOKEN.findall(text))
        cost = max(other) + sum(other) / len(other)
        cost += 0 if text[-1] in '.?!' else 4
        cost += 6 * any(t.lower() in GRIM and not forms_of(word, t)
                        for t in TOKEN.findall(text))
        cost += max(0, 5 - n) * 1.2 + max(0, n - 11) * 0.5
        return cost

    # Every example by the words in it, for words whose own senses have none.
    having = collections.defaultdict(list)
    for texts in examples.values():
        for t in texts:
            for token in set(x.lower() for x in TOKEN.findall(t)):
                if token.removesuffix("'s") in heads:
                    # "found" is taken for itself, never for "find".
                    having[token.removesuffix("'s")].append(t)
                    continue
                for b in bases(token)[1:]:
                    if b in heads:
                        having[b].append(t)
                        break

    rows = {}
    borrowed = 0
    for word in sorted(heads):
        picked = []
        seen = set()

        def take(found, limit):
            for _, text in sorted(found):
                if len(picked) >= limit:
                    return
                marked = mark(text, word)
                key = re.sub(r'\W', '', text.lower())
                if marked and key not in seen:
                    seen.add(key)
                    picked.append(marked)

        # One from each sense first, the most used senses first.
        own = [[(hardness(t, word), t) for t in examples.get(s, ())
                if mark(t, word)] for s in senses.get(word, ())]
        own = [sorted(o) for o in own if o]
        first = [(o[0][0] + 2.5 * i, o[0][1]) for i, o in enumerate(own)]
        take(first, PER_WORD)
        take([x for o in own for x in o[1:]], PER_WORD)
        if len(picked) < 2 and ' ' not in word:
            n = len(picked)
            take([(hardness(t, word), t) for t in having.get(word, ())
                  if t[-1] in '.?!'], 2)
            borrowed += len(picked) > n
        if picked:
            rows[word] = picked
    out = ROOT / 'assets/words/sentences.tsv'
    with open(out, 'w', encoding='utf-8', newline='\n') as f:
        for word in sorted(rows):
            f.write('\t'.join([word, *rows[word]]) + '\n')
    licence = [l.split(maxsplit=1)[1:]
               for l in open(folder / 'data.noun', encoding='latin-1')
               if l.startswith('  ')]
    (ROOT / 'assets/words/WORDNET-LICENSE.txt').write_text(
        '\n'.join(l[0].rstrip() if l else '' for l in licence) + '\n',
        encoding='utf-8')
    levels = [l.split('\t') for l in open(ROOT / 'assets/words/words.tsv',
                                          encoding='utf-8')]
    print(f'{len(rows)} of {len(heads)} words, '
          f'{sum(map(len, rows.values()))} examples, {borrowed} words helped '
          f'by other words, {out.stat().st_size // 1024} KB')
    for level in '0123':
        words = [l[0].lower() for l in levels if l[1] == level]
        print(f'level {level}: {sum(w in rows for w in words)} '
              f'of {len(words)}')


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(Path(sys.argv[1]))
