# ask: knowledge-map

**Units at risk because few people know them.** For each unit: who changed it, which part of the commits is theirs, and whether one person alone owns it. The most used of these units come first, because there a second person who knows the code helps most. One of the questions of the [`ask`](ask) verb.

It is a map of units, not a rating of people. No answer holds a total per person, and it must not be used to measure anybody's work.

## Asking it

```
drag-lint ask knowledge-map --project <App.dproj> [--since <rev|YYYY-MM-DD>] [--if-leaves "<person>"] [--no-names]
                            [--plain | --json | --html] [--cap N]
```

In the IDE: `drag-lint > Reports > Units at risk: few people know them (knowledge map)...`. The question is about the whole project, so it needs no `--target`.

| option | effect |
|---|---|
| `--since <rev or YYYY-MM-DD>` | where the history starts: a day, or a revision (its later commits). Default: the whole history |
| `--if-leaves "<person>"` | adds the list of units that nobody but this person has changed. The name is written as in the commits; case does not matter |
| `--no-names` | A1, A2, ... instead of names, and no full path, in every form of the answer. The letters follow the list of units and say nothing about the person |
| `--html` | prints the map as one page, for example `> map.html`. It holds no full path, no link and nothing that is loaded from elsewhere |
| `--json` | prints one `drag-lint/ask/1` document; its member `report` is the whole map (schema `drag-lint/knowledge-map/1`) |
| `--cap N` | how many units the chart and each list of the text show (default 20); the chart says how many it leaves out. The page and the JSON hold all |

The units must lie in a git or hg working copy. Without a history there is no answer: exit 1 and the reason. The history is read when you ask; nothing of it is stored in the index. The same index and history give the same `--json` and `--html`.

## An example

A small project with three invented people:

```text
> drag-lint ask knowledge-map --project Shop.dproj --if-leaves "Ben South" --plain
...
HISTORY 26 commit(s) from git, 2024-01-10 to 2026-06-30; 1 left out (over 40 files); 2 rename(s) followed
UNITS 6 unit(s) of the project; not on the map: 0 from libraries, 1 written by a generator; 0 without a counted commit

UNITS WITH A SINGLE OWNER: 3 of 6
  1. UBase @UBase.pas:1 -- used by 3; 2 people: Ada North 90 % (9 of 10, last 12 months 0 of 0, last 2024-06-08); Ben South 10 % (1 of 10, last 12 months 0 of 0, last 2024-05-01)
  2. UMid @UMid.pas:1 -- used by 2; 1 person: Ben South 100 % (2 of 2, last 12 months 0 of 0, last 2024-03-01)
  3. UIdle @UIdle.pas:1 -- used by 0; 1 person: Ben South 100 % (1 of 1, last 12 months 0 of 0, last 2024-02-01)

IF Ben South LEAVES: 2 unit(s) would have no other author
  1. UMid @UMid.pas:1 -- used by 2; ...
  2. UIdle @UIdle.pas:1 -- used by 0; ...
```

## How the numbers are made

* **Share**: the commits of the person that touched the unit, divided by all commits that touched it, rounded down.
* **Last 12 months**: the 365 days before the newest commit that was read, not before today. So the answer does not change while nobody commits.
* **Single owner**: one person has at least 90 % of the commits, and nobody else touched the unit in the last 12 months.
* **Used by**: how many units of the project name the unit in a `uses` clause. All lists put the most used unit first.
* **If a person leaves**: the units whose counted commits are all of that person.
* **Commits**: merges are not read, and a commit that touches more than 40 files (a formatter run, a folder move) counts for nobody. A rename is followed where git or hg reports one, also inside such a large commit.
* Units of libraries and units that a generator wrote (type library imports, a heading that says "do not edit") are not on the map; the answer says how many.

## One person with two names

People commit from several computers, with several spellings and addresses. Commits with the same name belong together, whatever the address. For the rest, put a `.mailmap` file in the root of the repository, in the [format of git](https://git-scm.com/docs/gitmailmap); it is used for hg too:

```text
Ben South <ben@example.invalid> <bsouth@example.invalid>
```

The answer has a note when one address was used under several names. Addresses are never printed.

## What the numbers cannot tell

* A commit says who saved a change, not who understands the code. Reading, reviews, talks, pair work and design leave no trace.
* A long and a short change count the same.
* Only the `.pas` file counts, not its form file. Code that came in by an import, or was moved from one file to another, belongs to the person who committed it.
* The history does not say who has left already.

So take the list as a start for a talk in the team: who else knows this unit, and what should be written down or shown to a second person?

## Passing it on

Names stay on your computer: they are in the answer you asked for and nowhere else. For anything that leaves the team, use `--no-names`. Then no form of the answer (text, `--json`, `--html`, the bundle folder) holds a name, an address or a full path, because a user folder can hold a name: a unit is shown with its path inside the project, a file outside the repository with its file name only. The page of `--html` is the easiest to read for others.

## On the map of the project

`drag-lint explorer --owners` colours the [Project Explorer](explorer) by the number of people who changed each unit. It holds counts only, no names.

See also [ask: change-coupling](ask-change-coupling) (units that change together) and [Repair order](repair-order) (where to start with lint findings).
