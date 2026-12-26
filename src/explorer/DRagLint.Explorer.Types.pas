unit DRagLint.Explorer.Types;

{ drag-lint 2.0 -- Project Explorer: the data that the parts of the `explorer` verb hand to each other. Records only.

  Order of work (DRagLint.CLI.Explorer), each step reads what the steps before it filled:
    1. DRagLint.Explorer.Store     LoadExplorerModel   Project, Root, Fingerprint, LeftOut, Units, Links, Facts
    1a. DRagLint.Explorer.Readme   FindReadme         the README fields of Facts, from the disk
    1b. DRagLint.Explorer.Overlay  AddCoverage ...    the measures that are not in the index: coverage, findings, changes
    2. DRagLint.Explorer.Share     MakeShareable       only for --no-source-links: removes every full path
    3. DRagLint.Explorer.Areas     GroupUnits          Areas, Units[].Area
    4. DRagLint.Explorer.Map       LayOutMap           Maps
    5. DRagLint.Explorer.Tour      PlanTour            Tour
    6. DRagLint.Explorer.TourHtml  TourHtml            the tour as an HTML fragment
    7. DRagLint.Explorer.Page      ExplorerPageHtml    the page (DRagLint.Explorer.Html.ExplorerJson for --json)

  Rules for every part:
    * Same index, README and overlay files, same bytes: no clock, no other file, no dictionary order, no database id in the output.
    * A position in an array is the identity inside the model; Units are ordered by lower-case path.
    * Texts are plain text. Only Html, TourHtml and Page write markup, and they escape with HtmlEscape. }

interface

uses
  System.SysUtils;

const
  /// <summary>An index field that points at nothing.</summary>
  EXPLORER_NONE = -1;
  /// <summary>Longest summary text in the model, in characters.</summary>
  EXPLORER_SUMMARY_CHARS = 200;
  /// <summary>How many tables and how many routines TExplorerFacts lists at most.</summary>
  EXPLORER_TOP_FACTS = 5;
  /// <summary>How many units TExplorerTable.Units names at most.</summary>
  EXPLORER_TABLE_UNITS = 5;
  /// <summary>Most boxes one map draws.</summary>
  EXPLORER_MAP_BOXES = 40;
  /// <summary>Most steps of the tour.</summary>
  EXPLORER_TOUR_STEPS = 15;  // dl:ok unused-global@87b4 -- REVIEWED 2026-12-20 v200 SELFLINT: read by the DLTester test DLT.Expltour.Plan and named in the Explorer.Tour doc; the index covers drag-lint.dproj only, not the test project
  /// <summary>A routine with more decision points than this counts as complex.</summary>
  EXPLORER_MANY_DECISIONS = 10;

type
  /// <summary>The explorer could not read the index.</summary>
  EExplorer = class(Exception);
  /// <summary>The index can be read but holds no unit of the project's own code.</summary>
  EExplorerNoUnits = class(EExplorer);

  /// <summary>Where a summary text comes from; the page names every source except eskDoc.</summary>
  TExplorerSummaryKind = (
    /// <summary>No text.</summary>
    eskNone,
    /// <summary>The DocInsight summary of the item itself.</summary>
    eskDoc,
    /// <summary>A unit without its own text: the summary of its main class, named in Source.</summary>
    eskClass,
    /// <summary>First sentence of the ordinary comment at the top of the unit.</summary>
    eskHeader);

  /// <summary>One line of description.</summary>
  TExplorerSummary = record
    /// <summary>Where Text comes from.</summary>
    Kind: TExplorerSummaryKind;
    /// <summary>Plain text on one line, at most EXPLORER_SUMMARY_CHARS; '' for eskNone.</summary>
    Text: string;
    /// <summary>The class name for eskClass, else ''.</summary>
    Source: string;
  end;

  /// <summary>One class or interface of a unit.</summary>
  TExplorerClass = record
    /// <summary>Name without the unit.</summary>
    Name: string;
    /// <summary>'class' or 'interface'.</summary>
    Kind: string;
    /// <summary>Line of the declaration.</summary>
    Line: Integer;
    /// <summary>Number of members.</summary>
    Members: Integer;
    /// <summary>Its description (eskDoc or eskNone).</summary>
    Summary: TExplorerSummary;
  end;

  /// <summary>The numbers the map can be coloured by.</summary>
  TExplorerMeasures = record
    /// <summary>Lines of the file, blank lines and comments included.</summary>
    Lines: Integer;
    /// <summary>Routines with a body.</summary>
    Routines: Integer;
    /// <summary>How many of Routines have more than EXPLORER_MANY_DECISIONS decision points.</summary>
    Complex: Integer;
    /// <summary>Lint findings; only with TExplorerModel.HasFindings.</summary>
    Findings: Integer;
    /// <summary>Lines the tests ran, of CoverLines; only with TExplorerModel.HasCoverage.</summary>
    CoveredLines: Integer;
    /// <summary>Lines the coverage report counts in this unit; 0 = the report does not know the unit.</summary>
    CoverLines: Integer;
    /// <summary>Commits that added or changed the file; only with TExplorerModel.ChangesSince.</summary>
    Changes: Integer;
    /// <summary>People who changed the file; 0 = no counted commit; only with TExplorerModel.HasOwners.</summary>
    Authors: Integer;
  end;

  /// <summary>One unit of the project's own code; a program file is one too.</summary>
  TExplorerUnit = record
    /// <summary>Unit name.</summary>
    Name: string;
    /// <summary>Full path; '' when the page must not hold source links.</summary>
    Path: string;
    /// <summary>Path below TExplorerModel.Root with '/' separators and no drive letter. Unique: the id of the unit
    /// in the page address (UnitHash) and in the JSON.</summary>
    RelPath: string;
    /// <summary>Line of the unit heading.</summary>
    Line: Integer;
    /// <summary>Its description.</summary>
    Summary: TExplorerSummary;
    /// <summary>Position in Areas; EXPLORER_NONE until GroupUnits ran.</summary>
    Area: Integer;
    /// <summary>How many own units use it.</summary>
    Users: Integer;
    /// <summary>All classes and interfaces by line, each once (no forward declaration).</summary>
    Classes: TArray<TExplorerClass>;
    /// <summary>Its numbers.</summary>
    Measures: TExplorerMeasures;
  end;

  /// <summary>One routine of the own code: a method, a routine outside classes, a routine inside another one, or the
  /// initialization or finalization part of a unit.</summary>
  TExplorerCode = record
    /// <summary>Its unit: position in Units.</summary>
    UnitIndex: Integer;
    /// <summary>Its class: position in Classes of the unit; EXPLORER_NONE outside the classes shown there.</summary>
    ClassIndex: Integer;
    /// <summary>Name below the class, else below the unit, without blanks: 'Add', 'TPoint.Offset' for a record, 'Load.Parse' for an
    /// inner routine.</summary>
    Name: string;
    /// <summary>Line of its body, else of its declaration.</summary>
    Line: Integer;
    /// <summary>Lines of its body; 0 without a body.</summary>
    BodyLines: Integer;
    /// <summary>Decision points; EXPLORER_NONE without a body.</summary>
    DecisionPoints: Integer;
    /// <summary>The own routines it calls, as far as the index is certain: positions in TExplorerModel.Code, ascending, each once, never
    /// itself.</summary>
    Calls: TArray<Integer>;
  end;

  /// <summary>All that links one own unit to another own unit, in one direction.</summary>
  TExplorerLink = record
    /// <summary>The unit that uses or calls: position in Units.</summary>
    FromUnit: Integer;
    /// <summary>The unit that is used or called: position in Units; never FromUnit.</summary>
    ToUnit: Integer;
    /// <summary>Number of uses entries.</summary>
    UsesCount: Integer;
    /// <summary>Number of calls the index resolved with confidence 'certain'.</summary>
    Calls: Integer;
    /// <summary>Line of the first uses entry in FromUnit; 0 when UsesCount is 0.</summary>
    FirstLine: Integer;
  end;

  /// <summary>A group of units that belong together.</summary>
  TExplorerArea = record
    /// <summary>Stable id without a running number: the folder, plus '#unit' for a split or '~family' for a name
    /// family; unique.</summary>
    Id: string;
    /// <summary>Name to show; unique.</summary>
    Name: string;
    /// <summary>One sentence: why these units are one area.</summary>
    Rule: string;
    /// <summary>Folder below Root with '/' separators; '.' for the root itself.</summary>
    Folder: string;
    /// <summary>Positions in Units, most used first, ties by position.</summary>
    Units: TArray<Integer>;
  end;

  /// <summary>One box of a map. Exactly one of Area and OpensMap is set; with neither the box is a list of areas.</summary>
  TExplorerBox = record
    /// <summary>Name to show.</summary>
    Name: string;
    /// <summary>The one area it stands for, or EXPLORER_NONE.</summary>
    Area: Integer;
    /// <summary>The map it opens (position in Maps), or EXPLORER_NONE.</summary>
    OpensMap: Integer;
    /// <summary>All areas inside, by position.</summary>
    Areas: TArray<Integer>;
    /// <summary>Row: 0 is the foundation at the bottom.</summary>
    Layer: Integer;
    /// <summary>Place in the row from the left.</summary>
    Order: Integer;
  end;

  /// <summary>Direction of an arrow against the layers.</summary>
  TExplorerArrowKind = (
    /// <summary>From a higher layer to a lower one.</summary>
    eakForward,
    /// <summary>The smaller direction of a pair used both ways.</summary>
    eakBack,
    /// <summary>Part of a cycle of forward arrows.</summary>
    eakTangle);

  /// <summary>The uses entries between two boxes of one map.</summary>
  TExplorerArrow = record
    /// <summary>The box that uses: position in Boxes.</summary>
    FromBox: Integer;
    /// <summary>The box that is used: position in Boxes; never FromBox.</summary>
    ToBox: Integer;
    /// <summary>Number of uses entries.</summary>
    UsesCount: Integer;
    /// <summary>Its direction.</summary>
    Kind: TExplorerArrowKind;
  end;

  /// <summary>One picture of at most EXPLORER_MAP_BOXES boxes.</summary>
  TExplorerMap = record
    /// <summary>The folder it opens, '.' for the first map.</summary>
    Folder: string;
    /// <summary>Its boxes.</summary>
    Boxes: TArray<TExplorerBox>;
    /// <summary>Its arrows, by FromBox, then ToBox.</summary>
    Arrows: TArray<TExplorerArrow>;
  end;

  /// <summary>A class the program file passes to Application.CreateForm.</summary>
  TExplorerForm = record
    /// <summary>Class name.</summary>
    Name: string;
    /// <summary>The unit that declares it: position in Units.</summary>
    UnitIndex: Integer;
    /// <summary>All wired events in its .dfm, those of its components included.</summary>
    WiredEvents: Integer;
    /// <summary>It descends from TDataModule, so it is no window.</summary>
    IsDataModule: Boolean;
  end;

  /// <summary>A database table the project's routines use.</summary>
  TExplorerTable = record
    /// <summary>Table name.</summary>
    Name: string;
    /// <summary>Number of own routines that read or write it.</summary>
    Routines: Integer;
    /// <summary>The units of those routines: positions in TExplorerModel.Units, each once, the unit with most of them first, ties by
    /// position; at most EXPLORER_TABLE_UNITS.</summary>
    Units: TArray<Integer>;
  end;

  /// <summary>A routine with many decision points.</summary>
  TExplorerRoutine = record
    /// <summary>Qualified name.</summary>
    Name: string;
    /// <summary>Its unit: position in Units.</summary>
    UnitIndex: Integer;
    /// <summary>Line of its body, else of its declaration.</summary>
    Line: Integer;
    /// <summary>Number of decision points.</summary>
    DecisionPoints: Integer;
  end;

  /// <summary>Facts for the tour that cannot be read from Units and Links.</summary>
  TExplorerFacts = record
    /// <summary>The README the next two fields come from, seen from the folder of the project file with '/' separators, for example
    /// '../README.md'; '' when there is none.</summary>
    ReadmeFile: string;
    /// <summary>Its first heading; '' when it has none.</summary>
    ReadmeTitle: string;
    /// <summary>Its first paragraph of prose, plain text; '' when it has none.</summary>
    ReadmeText: string;
    /// <summary>The program file: position in Units, or EXPLORER_NONE.</summary>
    ProgramUnit: Integer;
    /// <summary>Number of own forms, frames and data modules (.dfm files of own units).</summary>
    FormCount: Integer;
    /// <summary>Classes passed to Application.CreateForm, in source order.</summary>
    CreatedForms: TArray<TExplorerForm>;
    /// <summary>The first form the project file shows or runs itself (one element), or empty when there is none or when the index
    /// cannot say which form it is.</summary>
    ShownForms: TArray<TExplorerForm>;
    /// <summary>The most used tables, at most EXPLORER_TOP_FACTS; ties by name.</summary>
    Tables: TArray<TExplorerTable>;
    /// <summary>The own routines with most decision points, at most EXPLORER_TOP_FACTS; ties by name.</summary>
    Routines: TArray<TExplorerRoutine>;
  end;

  /// <summary>What a tour link opens.</summary>
  TExplorerTarget = (
    /// <summary>A unit; Index = position in Units.</summary>
    extUnit,
    /// <summary>An area; Index = position in Areas.</summary>
    extArea);

  /// <summary>One link of a tour step.</summary>
  TExplorerTourLink = record
    /// <summary>Text to show, for example a class name.</summary>
    Text: string;
    /// <summary>What it opens.</summary>
    Target: TExplorerTarget;
    /// <summary>Position in Units or Areas.</summary>
    Index: Integer;
  end;

  /// <summary>One step of the guided tour.</summary>
  TExplorerTourStep = record
    /// <summary>Fixed word for the kind of step, for example 'start' or 'area'.</summary>
    Kind: string;
    /// <summary>Heading.</summary>
    Title: string;
    /// <summary>One sentence: why the tour stops here.</summary>
    Why: string;
    /// <summary>At most five links.</summary>
    Links: TArray<TExplorerTourLink>;
    /// <summary>Facts, one line each.</summary>
    Facts: TArray<string>;
  end;

  /// <summary>Everything the page and the JSON show.</summary>
  TExplorerModel = record
    /// <summary>Name of the project: the index file without its extension.</summary>
    Project: string;
    /// <summary>Common folder of the own units with a closing backslash; '' when they share none or when the page must
    /// not hold paths.</summary>
    Root: string;
    /// <summary>Indexer fingerprint of the index.</summary>
    Fingerprint: string;
    /// <summary>When the index last took in a file, in seconds since 1970 (UTC), read from the index; 0 when unknown.</summary>
    IndexedUnix: Int64;
    /// <summary>Units in the index that are not the project's own code.</summary>
    LeftOut: Integer;
    /// <summary>The own units, by lower-case path (ordinal).</summary>
    Units: TArray<TExplorerUnit>;
    /// <summary>The links, by FromUnit, then ToUnit; one record for a pair.</summary>
    Links: TArray<TExplorerLink>;
    /// <summary>The own routines, by UnitIndex, then place in the file.</summary>
    Code: TArray<TExplorerCode>;
    /// <summary>A coverage report was imported for this index.</summary>
    HasCoverage: Boolean;
    /// <summary>Lint findings were read.</summary>
    HasFindings: Boolean;
    /// <summary>The day or revision from which commits were counted; '' when they were not.</summary>
    ChangesSince: string;
    /// <summary>Measures.Authors was counted.</summary>
    HasOwners: Boolean;
    /// <summary>Extra facts for the tour.</summary>
    Facts: TExplorerFacts;
    /// <summary>The areas, by Id (ordinal); every unit is in exactly one.</summary>
    Areas: TArray<TExplorerArea>;
    /// <summary>The maps; Maps[0] is the one the page opens with.</summary>
    Maps: TArray<TExplorerMap>;
    /// <summary>The tour; empty when there is none.</summary>
    Tour: TArray<TExplorerTourStep>;
  end;

implementation

end.
