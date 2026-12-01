unit DRagLint.FieldRepo.DfmWrite;

{ drag-lint 1.54 -- lane TT-DFMWRITE: the byte-level editors of the repository -> DFM text engine (design
  2026-11-22-field-repository-v2-design.md section 9): a text DFM and the published field list of its unit. Both
  record edits against the bytes they were created from; every byte outside an edit is copied unchanged, whatever its
  encoding, line end or indentation. Generated text is 7-bit ASCII and is produced by the RTL itself. Only
  WriteOutputs touches files. }

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>Raised when a DFM or unit cannot be edited safely; nothing has been changed then.</summary>
  EDfmWriteError = class(Exception);

  /// <summary>One edit: replace Len bytes at Pos by Text (7-bit ASCII).</summary>
  TDfmwEdit = record
    /// <summary>0-based byte offset into the original bytes.</summary>
    Pos: Integer;
    /// <summary>Number of original bytes replaced; 0 = insertion.</summary>
    Len: Integer;
    /// <summary>The new text.</summary>
    Text: string;
  end;

  /// <summary>One property of a DFM object (0-based byte offsets, ends exclusive).</summary>
  TDfmwProp = record
    /// <summary>Property name as written (dotted for a sub-property).</summary>
    Name: string;
    /// <summary>Start of the name.</summary>
    Start: Integer;
    /// <summary>The byte after the `=`.</summary>
    EqualEnd: Integer;
    /// <summary>The value's bytes.</summary>
    ValueStart: Integer;
    ValueEnd: Integer;
  end;

  /// <summary>One `object` / `inherited` / `inline` block.</summary>
  TDfmwObject = record
    /// <summary>object, inherited or inline (lower case).</summary>
    Kind: string;
    /// <summary>Component name; '' when the header has none.</summary>
    Name: string;
    /// <summary>Class name.</summary>
    ObjClass: string;
    /// <summary>Index of the enclosing object, -1 for the root.</summary>
    Parent: Integer;
    /// <summary>Start of the header word and end of the header.</summary>
    Start: Integer;
    HeaderEnd: Integer;
    /// <summary>Start of the closing `end` and the byte after it.</summary>
    EndStart: Integer;
    Finish: Integer;
    /// <summary>Own properties in file order (those of child objects and collection items excluded).</summary>
    Props: TArray<TDfmwProp>;
  end;

  /// <summary>One string literal of a DFM property value.</summary>
  TDfmwString = record
    /// <summary>Index of its object in Objects.</summary>
    ObjectIndex: Integer;
    /// <summary>The object's property; the collection property for a string of an item.</summary>
    Prop: string;
    /// <summary>The property the string belongs to: of the collection item, else the same as Prop.</summary>
    ItemProp: string;
    /// <summary>The decoded string.</summary>
    Text: string;
  end;

  /// <summary>Byte buffer with recorded edits.</summary>
  /// <remarks>Not thread-safe. The edits never overlap: Output raises otherwise.</remarks>
  TDfmwBuffer = class
  strict private
    FBytes: TBytes;
    FFileName: string;
    FEdits: TArray<TDfmwEdit>;
    function SortedEdits: TArray<TDfmwEdit>;
  strict protected
    procedure Fail(const pMessage: string);
    procedure Edit(pPos, pLen: Integer; const pText: string; pByteText: Boolean = False);
    function LineStart(pPos: Integer): Integer;
    function LineEnd(pPos: Integer): Integer;
    function IsBlank(pFrom, pTo: Integer): Boolean;
    procedure CheckWholeLine(pFrom, pTo: Integer; const pWhat: string);
    function EolAt(pPos: Integer): string;
    function IndentAt(pPos: Integer): string;
    function Slice(pFrom, pTo: Integer): string;
    function BomLength: Integer;
    property Bytes: TBytes read FBytes;
  public
    /// <summary>Takes a reference to the bytes; they are never modified.</summary>
    /// <param name="pBytes">The file's bytes as read from disk.</param>
    /// <param name="pFileName">Name used in messages.</param>
    /// <exception cref="EDfmWriteError">The bytes are UTF-16.</exception>
    constructor Create(const pBytes: TBytes; const pFileName: string);
    /// <summary>The bytes with the recorded edits applied; the original bytes when there are none.</summary>
    /// <returns>New bytes.</returns>
    /// <exception cref="EDfmWriteError">Two edits overlap.</exception>
    function Output: TBytes;
    /// <summary>Forgets the recorded edits.</summary>
    procedure ClearEdits;
  end;

  /// <summary>A text DFM.</summary>
  TDfmDocument = class(TDfmwBuffer)  // dl:ok high-response@3b22 -- REVIEWED 2026-11-24 INT-W2: byte-exact document: reader, editor and writer share one buffer
  strict private
    FObjects: TArray<TDfmwObject>;
    FUtf8: Boolean;
    FPos: Integer;
    procedure Parse;
    procedure SkipBlanks;
    function At(pChar: Char): Boolean;
    function ReadWord: string;
    procedure ReadHeader(const pKind: string; pStart, pParent: Integer);
    procedure ReadProp(const pName: string; pStart, pOwner: Integer);
    procedure SkipValue;
    procedure SkipQuoted;
    procedure SkipList(pClose: Char);
    procedure CollectStrings(pObject, pProp: Integer; pList: TList<TDfmwString>);
    function InsertPosition(pObject: Integer; const pName: string; const pOrder: TArray<string>): Integer;
    function ChildInsertPosition(pParent: Integer; const pSiblings: TArray<string>): Integer;
  public
    /// <summary>Parses a text DFM.</summary>
    /// <param name="pBytes">The file's bytes.</param>
    /// <param name="pFileName">Name used in messages.</param>
    /// <exception cref="EDfmWriteError">A binary DFM, a text the RTL cannot convert to binary, or one this reader does
    /// not understand.</exception>
    constructor Create(const pBytes: TBytes; const pFileName: string);
    /// <summary>Finds a component.</summary>
    /// <param name="pName">Component name (case-insensitive).</param>
    /// <param name="pParentName">Name of the enclosing object, '' = any.</param>
    /// <returns>Its index in Objects, -1 = none.</returns>
    /// <exception cref="EDfmWriteError">More than one component matches (an inline frame may repeat a name).</exception>
    function FindObject(const pName, pParentName: string): Integer;
    /// <summary>Text of a property value: the decoded string of a string literal, else the value as written.</summary>
    /// <param name="pObject">Index in Objects.</param>
    /// <param name="pName">Property name (case-insensitive).</param>
    /// <param name="pText">Receives the text; '' when absent.</param>
    /// <returns>True when the object's block states the property.</returns>
    function TryProp(pObject: Integer; const pName: string; out pText: string): Boolean;
    /// <summary>Records: give a property a value (added when the block does not state it).</summary>
    /// <param name="pObject">Index in Objects.</param>
    /// <param name="pName">Property name.</param>
    /// <param name="pLiteral">DFM text of the value, lines separated by CRLF, as DfmStringLiteral returns it.</param>
    /// <param name="pOrder">Property names in streaming order; an added property goes where the IDE would write it, a
    /// name not in the list after all others.</param>
    /// <param name="pByteText">True when pLiteral holds one BYTE per character, bytes above 127 included (old DFM text read
    /// back as it is, a TDBGrid Columns value): such characters are written as the byte they are. False (default): the literal
    /// must be 7-bit ASCII, as DfmStringLiteral returns it.</param>
    /// <exception cref="EDfmWriteError">The neighbouring text is not one property per line.</exception>
    procedure SetProp(pObject: Integer; const pName, pLiteral: string; const pOrder: TArray<string>; pByteText: Boolean = False);
    /// <summary>Records: remove a property's line(s); nothing when the block does not state it.</summary>
    /// <param name="pObject">Index in Objects.</param>
    /// <param name="pName">Property name.</param>
    /// <exception cref="EDfmWriteError">The property shares its line with other text.</exception>
    procedure RemoveProp(pObject: Integer; const pName: string);
    /// <summary>The in-place editor a DevExpress item (a grid column) states: `PropertiesClassName` and its
    /// `Properties.*` lines.</summary>
    /// <param name="pObject">Index in Objects; any other value = no editor.</param>
    /// <param name="pClassName">Receives the class name without the quotes; '' when the block states none.</param>
    /// <param name="pProperties">Receives the `Properties.*` lines in the form of TFrGridColumn.Properties (file
    /// order, CRLF between lines, the indentation of the property removed from every line of its value, no blanks at
    /// a line end, no CRLF after the last line); '' = none.</param>
    /// <returns>True when the block states PropertiesClassName or a Properties.* line.</returns>
    /// <remarks>Reads the bytes of the file; a recorded change does not show.</remarks>
    function TryEditor(pObject: Integer; out pClassName, pProperties: string): Boolean;
    /// <summary>Records: give a DevExpress item this in-place editor in place of the one it states.</summary>
    /// <param name="pObject">Index in Objects.</param>
    /// <param name="pClassName">Editor properties class (an identifier); '' with no pProperties = state no editor.</param>
    /// <param name="pProperties">The `Properties.*` lines as TryEditor gives them (CRLF or LF between lines).</param>
    /// <exception cref="EDfmWriteError">pObject is no index in Objects; pClassName is not an identifier; lines without a
    /// class; a line that is neither a `Properties.NAME =` line nor an indented line of the value before it; a stated
    /// editor line that shares its line with other text.</exception>
    /// <remarks>The stated PropertiesClassName and Properties.* lines go; the new lines take the place of the first of
    /// them, else they follow Tag, Caption, AlternateCaption and DataBinding.* (where the IDE writes them), with the
    /// class name first: the form reader needs the class before its properties. No other byte changes.</remarks>
    procedure SetEditor(pObject: Integer; const pClassName, pProperties: string);
    /// <summary>Records: add a child object.</summary>
    /// <param name="pParent">Index of the parent in Objects.</param>
    /// <param name="pBlock">Lines of the block, indented relative to the block (DfmBlockOfStream).</param>
    /// <param name="pSiblings">Component names; the block goes after the last child among them, else before the first
    /// child, else before the parent's `end`.</param>
    /// <exception cref="EDfmWriteError">The neighbouring text is not line-structured.</exception>
    procedure InsertChild(pParent: Integer; const pBlock, pSiblings: TArray<string>);
    /// <summary>Records: remove an object with everything in it.</summary>
    /// <param name="pObject">Index in Objects.</param>
    /// <exception cref="EDfmWriteError">Its first or last line holds other text.</exception>
    procedure RemoveObject(pObject: Integer);
    /// <summary>Properties (collection items included) whose value names a component outside a string.</summary>
    /// <param name="pName">Component name.</param>
    /// <returns>`Component.Property` per reference, the component's own properties excluded.</returns>
    function ReferencesTo(const pName: string): TArray<string>;
    /// <summary>Every string of every property (collection items and string lists included; a string list gives one
    /// entry per line).</summary>
    /// <returns>The strings in file order; binary data is not searched.</returns>
    function Strings: TArray<TDfmwString>;
    /// <summary>Every object, parents before children, in file order.</summary>
    property Objects: TArray<TDfmwObject> read FObjects;
  end;

  /// <summary>One identifier, symbol or string literal of a unit.</summary>
  TDfmwToken = record
    /// <summary>The text as written.</summary>
    Text: string;
    /// <summary>0-based byte offset; Pos + Len = end.</summary>
    Pos: Integer;
    Len: Integer;
  end;

  /// <summary>A published field declaration `Name: TClass;`.</summary>
  TDfmwDecl = record
    /// <summary>Field name and class.</summary>
    Name: string;
    DeclClass: string;
    /// <summary>First byte of the declaration and the byte after its `;`.</summary>
    Start: Integer;
    Finish: Integer;
    /// <summary>True for a name of a list `A, B: T;`.</summary>
    Grouped: Boolean;
  end;

  /// <summary>The unit of a form: only its component declarations are edited.</summary>
  TDfmUnitDocument = class(TDfmwBuffer)  // dl:ok high-response@308a -- REVIEWED 2026-11-24 INT-W2: byte-exact document: reader, editor and writer share one buffer
  strict private
    FTokens: TArray<TDfmwToken>;
    FComments: TArray<TDfmwToken>; // directives included
    FConditionals: TArray<TDfmwToken>; // Text = IFDEF, ELSE, ENDIF, ...
    function DirectiveWord(pStart: Integer): string;
    function ConditionsAt(pPos: Integer): string;
    function IsSafePlace(pHeader, pStop, pPos: Integer): Boolean;
    function ReadSection(const pClass: string; out pHeader, pStop: Integer): TArray<TDfmwDecl>;
    procedure Tokenize;
    function SkipComment(var pPos: Integer): Boolean;
    function SkipString(pPos: Integer): Integer;
    function SkipWord(pPos: Integer): Integer;
    function TokenContext(pIndex: Integer): Integer;
    function OpenContext(pOpen: Integer): Integer;
    function AssignContext(pColon: Integer): Integer;
    function ConstName(pIndex: Integer): Integer;
    function IsWordToken(pIndex: Integer): Boolean;
    function UnitCodeEnd: Integer;
    function FindClassHeader(const pClass: string): Integer;
    function AfterAncestors(pToken: Integer): Integer;
    function ReadDecl(var pToken: Integer; var pDecls: TArray<TDfmwDecl>): Boolean;
    procedure CheckLineOfItsOwn(pStart, pFinish: Integer; const pName: string);
  public
    /// <summary>Reads the tokens of a unit (comments, directives and strings are told apart).</summary>
    /// <param name="pBytes">The file's bytes.</param>
    /// <param name="pFileName">Name used in messages.</param>
    /// <exception cref="EDfmWriteError">The bytes are UTF-16.</exception>
    constructor Create(const pBytes: TBytes; const pFileName: string);
    /// <summary>Component declarations of a class: the fields before its first method or other visibility.</summary>
    /// <param name="pClass">Class name.</param>
    /// <returns>The declarations in order.</returns>
    /// <exception cref="EDfmWriteError">The unit does not declare the class, or declares it more than once (conditional
    /// compilation).</exception>
    function Declarations(const pClass: string): TArray<TDfmwDecl>;
    /// <summary>True when the interface section uses one of the units.</summary>
    /// <param name="pUnits">Unit names (case-insensitive).</param>
    /// <returns>True when found.</returns>
    function UsesAny(const pUnits: TArray<string>): Boolean;
    /// <summary>How many times a token occurs in the code (comments excluded).</summary>
    /// <param name="pText">An identifier or a string literal with its quotes (case-insensitive).</param>
    /// <returns>The number of tokens.</returns>
    function Mentions(const pText: string): Integer;
    /// <summary>True when a string literal of the code that REFERS to a field has the name as a word: the name alone, an
    /// entry of a list `A;B` or `A:D`, a part of a filter. A reference is a literal anywhere in the argument list of
    /// FieldByName / FindField / Locate / Lookup (a nested call or a concatenation included), anywhere in the value given
    /// to Filter, IndexFieldNames, MasterFields, KeyFields, LookupKeyFields, LookupResultField, ListField, DataField,
    /// FieldName or Sort (`Filter := Format('F > %d', [N])`, `'A;' + 'F'`), an index in square brackets after a name,
    /// `)` or `]` (`DataSet['F']`, `FieldValues['F']`), or a `:name` parameter anywhere in a SQL text (SQL.Add,
    /// SQL.Text). A constant `C = 'F'` or `C: string = 'F'` of the unit counts where its NAME stands in one of those
    /// places.</summary>
    /// <remarks>1.55 Q17 B (owner 2026-11-26): any other string (a message, a caption, a log line, a set constructor,
    /// an argument of Format in a message) only has the same word and does not count; 1.54 counted every string. Not
    /// followed: a variable that holds the name (`S := 'F'; FieldByName(S)`), a resourcestring, a constant of another
    /// unit. An index of any other string-keyed property (`Ini.Values['F']`) does count: the unit is not typed here, and
    /// a field delete that is refused once too often is undone by hand, one that breaks at run time is not seen.</remarks>
    /// <param name="pName">A field name (case-insensitive).</param>
    /// <returns>True when found.</returns>
    function NamesInString(const pName: string): Boolean;
    /// <summary>Records: declare a component.</summary>
    /// <param name="pClass">The form class.</param>
    /// <param name="pName">Component name.</param>
    /// <param name="pFieldClass">Component class.</param>
    /// <param name="pAfter">Component names; the line goes after the last declaration among them, else after the last
    /// declaration, else after the class header. A place that a conditional directive compiles away while the rest of
    /// the published section stays, or one inside a comment, is passed over.</param>
    /// <exception cref="EDfmWriteError">The class is missing or declared more than once, the neighbouring line holds
    /// other code, or every place is inside a conditional.</exception>
    procedure AddField(const pClass, pName, pFieldClass: string; const pAfter: TArray<string>);
    /// <summary>Records: remove a component's declaration.</summary>
    /// <param name="pClass">The form class.</param>
    /// <param name="pName">Component name; nothing happens when it is not declared.</param>
    /// <exception cref="EDfmWriteError">The declaration shares its line or its type with another one.</exception>
    procedure RemoveField(const pClass, pName: string);
    /// <summary>Records: declare and implement a new event handler of the form class.</summary>
    /// <param name="pClass">The form class.</param>
    /// <param name="pName">Method name; no token of the unit may have it yet.</param>
    /// <param name="pParams">Parameter list without the parentheses.</param>
    /// <param name="pBody">Lines between `begin` and `end;`, each ending in a line end (any; they get the unit's).</param>
    /// <remarks>The declaration goes on a line of its own before the first token after the component declarations
    /// (fields before methods); the method before `initialization`, `finalization`, the `begin` of a unit that ends in
    /// `begin ... end.`, or the final `end.`.</remarks>
    /// <exception cref="EDfmWriteError">The class is missing or declared twice, the unit already has the name,
    /// either place is not a line of its own outside a conditional, or the blocks of the unit do not pair up to its
    /// final `end.` (the place of the method cannot be told).</exception>
    procedure AddMethod(const pClass, pName, pParams, pBody: string);
  end;

  /// <summary>The new content of one file.</summary>
  TDfmwOutput = record
    /// <summary>Path.</summary>
    FileName: string;
    /// <summary>The bytes the plan was made from.</summary>
    OldBytes: TBytes;
    /// <summary>The bytes to write.</summary>
    NewBytes: TBytes;
  end;

  /// <summary>Puts pNew in the place of pFile, which keeps its old content as pBackup (the Windows ReplaceFile).</summary>
  /// <param name="pFile">The file to replace.</param>
  /// <param name="pNew">The complete new file.</param>
  /// <param name="pBackup">Name the old file gets.</param>
  /// <returns>False = failed; the reason is in GetLastError and any of the files may be missing or renamed.</returns>
  TDfmwReplaceFile = reference to function(const pFile, pNew, pBackup: string): Boolean;

var
  /// <summary>Test seam: fault injection for WriteOutputs. nil (always, outside the unit tests) = Windows.</summary>
  DfmwReplaceFileHook: TDfmwReplaceFile;  // dl:ok read-never-assigned@d737 -- REVIEWED 2026-11-24 INT-W2: test seam, set by tests/fieldrepo/DfmWriteTests.dpr only

/// <summary>The bytes of a text DFM as a binary DFM, converted by the RTL: proof that Delphi can read the text.</summary>
/// <param name="pText">Text DFM bytes.</param>
/// <returns>Binary DFM bytes.</returns>
/// <exception cref="EDfmWriteError">The RTL refuses the text; its message is kept.</exception>
function DfmTextToBinary(const pText: TBytes): TBytes;  // dl:ok unused-public-symbol@ff0a -- REVIEWED 2026-11-23 DFMWFIX: tests/fieldrepo/DfmWriteTests.dpr calls it; outside this project index

/// <summary>A DFM string literal as the IDE writes it (quotes, #nnn, continuation lines).</summary>
/// <param name="pValue">The string.</param>
/// <returns>7-bit ASCII, everything the RTL writes after the `=`; continuation lines are separated by CRLF and indented
/// relative to the property's object.</returns>
function DfmStringLiteral(const pValue: string): string;

/// <summary>What a DFM value stands for: the string of a string literal, else the value without blanks around it.</summary>
/// <param name="pLiteral">A value as SetProp takes it.</param>
/// <returns>The text TryProp gives for it.</returns>
function DfmLiteralText(const pLiteral: string): string;

/// <summary>Editor properties text in the one form it is compared and stored in (TFrGridColumn.Properties).</summary>
/// <param name="pProperties">`Properties.*` lines, CRLF or LF between them.</param>
/// <returns>The lines with CRLF between them, no blanks at a line end, no empty line after the last one.</returns>
function DfmEditorText(const pProperties: string): string;

/// <summary>The lines an in-place editor takes in the block of its item.</summary>
/// <param name="pClassName">Editor properties class; '' with no pProperties = no line.</param>
/// <param name="pProperties">`Properties.*` lines as TDfmDocument.TryEditor gives them.</param>
/// <returns>`PropertiesClassName = 'CLASS'`, then the lines of DfmEditorText(pProperties); not indented.</returns>
/// <exception cref="EDfmWriteError">pClassName is not an identifier; lines without a class; a line that is neither a
/// `Properties.NAME =` line nor an indented line of the value before it.</exception>
function DfmEditorBlock(const pClassName, pProperties: string): TArray<string>;

/// <summary>The text block of a component as the RTL writes it.</summary>
/// <param name="pBinary">A component stream (TStream.WriteComponent).</param>
/// <returns>Lines without line breaks, from the `object` line to its `end`.</returns>
function DfmBlockOfStream(const pBinary: TBytes): TArray<string>;

/// <summary>Writes all files or none, with a backup of every file beside it.</summary>
/// <param name="pOutputs">New contents.</param>
/// <returns>The backup of each file. Backup name: `FILE.before-write-dfm-yyyymmdd-hhnnss`, never an existing file.</returns>
/// <exception cref="EDfmWriteError">A file does not have its OldBytes any more, or cannot be written; the files written
/// before it have their old bytes again and the message names the backups.</exception>
/// <remarks>Every file is checked before the first byte is written, and replaced by a complete new one.</remarks>
function WriteOutputs(const pOutputs: TArray<TDfmwOutput>): TArray<string>;

/// <summary>Index of a declaration.</summary>
/// <param name="pDecls">Declarations.</param>
/// <param name="pName">Field name (case-insensitive).</param>
/// <returns>The index, -1 = none.</returns>
function IndexOfDecl(const pDecls: TArray<TDfmwDecl>; const pName: string): Integer;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.Math,
  System.StrUtils;

const
  TAB = 9;
  LF = 10;
  CR = 13;
  QUOTE = 39; // apostrophe
  { what a token of the code is part of, see TokenContext }
  STRING_PLAIN = 0;
  STRING_FIELD = 1;
  STRING_SQL = 2;
  OFFSET_SQL_CALL = 3;     // SQL.Add('text'): the string is inside the parenthesis, counted from it
  OFFSET_TYPED_CONST = 4;  // Name: string = 'text'
  OFFSET_CONST = 2;        // Name = 'text'
  OFFSET_ASSIGN_PROP = 1;  // Prop := ..., counted back from the colon
  OFFSET_ASSIGN_SQL = 3;   // SQL.Text := ..., counted back from the colon
  REFERENCE_CALLS: array[0..3] of string = ('FieldByName', 'FindField', 'Locate', 'Lookup');
  { where the walk back from a token ends: the statement or declaration it is part of starts after one of these }
  STATEMENT_STOPS: array[0..15] of string = (';', 'begin', 'then', 'else', 'do', 'try', 'repeat', 'finally', 'except', 'end',
    'const', 'var', 'type', 'implementation', 'interface', 'resourcestring');
  { words that can stand before `[` without making it an index: a set constructor, an attribute }
  NO_INDEX_WORDS: array[0..27] of string = ('in', 'of', 'array', 'then', 'else', 'do', 'to', 'downto', 'and', 'or', 'not', 'xor',
    'div', 'mod', 'shl', 'shr', 'is', 'as', 'if', 'while', 'until', 'case', 'public', 'private', 'protected', 'published',
    'strict', 'class');
  { what opens a block that its own `end` closes }
  BLOCK_STARTS: array[0..3] of string = ('begin', 'try', 'case', 'asm');
  TYPE_BLOCK_STARTS: array[0..4] of string = ('record', 'class', 'object', 'interface', 'dispinterface');
  WORD_RECORD = 'record';
  WORD_BEGIN = 'begin';
  REFERENCE_PROPS: array[0..9] of string = ('Filter', 'IndexFieldNames', 'MasterFields', 'KeyFields', 'LookupKeyFields',
    'LookupResultField', 'ListField', 'DataField', 'FieldName', 'Sort');
  FIRST_NON_ASCII = $80;
  LAST_BLANK = 32;
  BYTE_MASK = $FF;
  LAST_ASCII = #$7E;
  UTF16_BOM_LENGTH = 2;
  UTF16_FIRST = $FE; // FE FF and FF FE are the two UTF-16 marks
  NAIVE_CHUNK = 48; // characters per line of the literal handed to the RTL (TParser has a line limit)
  MULTI_LINE_QUOTES = 3;
  STEP = '  '; // one nesting level of a DFM
  CRLF = #13#10;
  PROP_EDITOR_CLASS = 'PropertiesClassName';
  EDITOR_PREFIX = 'Properties.';
  EDITOR_LINE = '^Properties\.[A-Za-z_][A-Za-z0-9_.]*\s*=';
  BINDING_PREFIX = 'DataBinding.';
  { what the IDE writes before the editor of a grid column }
  BEFORE_EDITOR: array[0..2] of string = ('Tag', 'Caption', 'AlternateCaption');
  WORD_END = 'end';
  WORD_IMPLEMENTATION = 'implementation';
  RESOURCE_BYTE = $FF;
  UTF8_BOM: array[0..2] of Byte = ($EF, $BB, $BF);
  BINARY_SIGNATURE: array[0..3] of Byte = (Ord('T'), Ord('P'), Ord('F'), Ord('0'));
  BLOCK_KINDS: array[0..2] of string = ('object', 'inherited', 'inline');
  PROBE_PROP = 'P =';
  PROBE_HEAD = 'object A: TB' + CRLF + '  ' + PROBE_PROP + ' ';
  PROBE_TAIL = CRLF + WORD_END + CRLF;
  REFERENCE_BREAKS: array[0..11] of Char = (' ', '.', '=', '(', ')', '[', ']', '<', '>', ',', #13, #10);
  BACKUP_STAMP = '.before-write-dfm-';
  NEW_FILE_STAMP = '.write-dfm-new';
  OLD_FILE_STAMP = '.write-dfm-old'; // the file being replaced, for the moment of the replacement
  DIRECTIVE_MARK = '$';
  PAREN_COMMENT_LENGTH = 2; // (* and //
  CONDITIONAL_OPENS: array[0..3] of string = ('IF', 'IFDEF', 'IFNDEF', 'IFOPT');
  CONDITIONAL_BRANCHES: array[0..1] of string = ('ELSE', 'ELSEIF');
  CONDITIONAL_CLOSES: array[0..1] of string = ('ENDIF', 'IFEND');
  MEMBER_STOPS: array[0..17] of string = ('private', 'protected', 'public', 'strict', WORD_END, 'procedure', 'function',
    'constructor', 'destructor', 'property', 'class', 'const', 'type', 'var', '[', 'automated', 'operator', 'threadvar');

{ ---- RTL helpers ---- }

function DfmTextToBinary(const pText: TBytes): TBytes;
var
  VIn, VOut: TBytesStream;
begin
  VIn := TBytesStream.Create(pText);
  VOut := TBytesStream.Create;
  try
    try
      ObjectTextToBinary(VIn, VOut);
    except
      on E: Exception do
        raise EDfmWriteError.Create('Delphi cannot read the DFM text: ' + E.Message);
    end;
    Result := Copy(VOut.Bytes, 0, VOut.Size);
  finally
    VOut.Free;
    VIn.Free;
  end;
end;

function BinaryToText(const pBinary: TBytes): string;
var
  VIn, VOut: TBytesStream;
begin
  VIn := TBytesStream.Create(pBinary);
  VOut := TBytesStream.Create;
  try
    ObjectBinaryToText(VIn, VOut);
    Result := TEncoding.UTF8.GetString(VOut.Bytes, 0, VOut.Size);
  finally
    VOut.Free;
    VIn.Free;
  end;
end;

function DfmBlockOfStream(const pBinary: TBytes): TArray<string>;
begin
  Result := TrimRight(BinaryToText(pBinary)).Split([CRLF]);
end;

function DfmStringLiteral(const pValue: string): string;
var
  VI: Integer;
  VText: TStringBuilder;
begin
  VText := TStringBuilder.Create(PROBE_HEAD);
  try
    if pValue = '' then
      VText.Append('''''');
    for VI := 1 to Length(pValue) do
    begin
      if (VI > 1) and (VI mod NAIVE_CHUNK = 1) then
        VText.Append(' +').Append(CRLF);
      VText.Append('#').Append(Ord(pValue[VI]));
    end;
    VText.Append(PROBE_TAIL);
    Result := BinaryToText(DfmTextToBinary(TEncoding.ASCII.GetBytes(VText.ToString)));
  finally
    VText.Free;
  end;
  Result := Result.Substring(Result.IndexOf(PROBE_PROP) + Length(PROBE_PROP));
  Result := TrimRight(Result.Substring(0, Result.LastIndexOf(WORD_END)));
end;

function IndexOfDecl(const pDecls: TArray<TDfmwDecl>; const pName: string): Integer;
var
  VI: Integer;
begin
  Result := -1;
  for VI := 0 to High(pDecls) do
    if SameText(pDecls[VI].Name, pName) then
      Exit(VI);
end;

function StartsWithBytes(const pBytes: TBytes; const pStart: array of Byte): Boolean;
var
  VI: Integer;
begin
  Result := Length(pBytes) >= Length(pStart);
  if Result then
    for VI := 0 to High(pStart) do  // dl:ok index-possibly-out-of-range@b945 -- REVIEWED 2026-11-23 TT-DFMWRITE: Result is True only when pBytes is at least as long as pStart
      Result := Result and (pBytes[VI] = pStart[VI]);
end;

{ TDfmwBuffer }

constructor TDfmwBuffer.Create(const pBytes: TBytes; const pFileName: string);
begin
  inherited Create;
  FBytes := pBytes;
  FFileName := pFileName;
  if (Length(pBytes) >= UTF16_BOM_LENGTH) and (pBytes[0] >= UTF16_FIRST) and (pBytes[1] >= UTF16_FIRST) then
    Fail('UTF-16 text is not edited');
end;

procedure TDfmwBuffer.Fail(const pMessage: string);
begin
  raise EDfmWriteError.Create(FFileName + ': ' + pMessage);
end;

procedure TDfmwBuffer.ClearEdits;
begin
  FEdits := nil;
end;

procedure TDfmwBuffer.Edit(pPos, pLen: Integer; const pText: string; pByteText: Boolean);
var
  VEdit: TDfmwEdit;
  VC: Char;
begin
  for VC in pText do
    if VC > (if pByteText then Char(BYTE_MASK) else LAST_ASCII) then
      Fail('the new text is not ASCII: ' + Trim(pText));
  VEdit.Pos := pPos;
  VEdit.Len := pLen;
  VEdit.Text := pText;
  FEdits := FEdits + [VEdit];
end;

{ By position; an insertion before a replacement at the same place, insertions in the order they were recorded. }
function TDfmwBuffer.SortedEdits: TArray<TDfmwEdit>;
var
  VI, VJ: Integer;
  VEdit: TDfmwEdit;
begin
  Result := Copy(FEdits);
  for VI := 1 to High(Result) do
  begin
    VEdit := Result[VI];
    VJ := VI - 1;
    while (VJ >= 0) and ((Result[VJ].Pos > VEdit.Pos)
      or ((Result[VJ].Pos = VEdit.Pos) and (Result[VJ].Len > 0) and (VEdit.Len = 0))) do
    begin
      Result[VJ + 1] := Result[VJ];
      Dec(VJ);
    end;
    Result[VJ + 1] := VEdit;
  end;
end;

{ The bytes of a text that holds one byte per character (a DFM read byte by byte): the low byte of each character; a
  character above 255 cannot be such a byte and becomes '?'. ASCII encoding turned every byte above 127 into '?'. }
function OneBytePerChar(const pText: string): TBytes;
var
  VI: Integer;
begin
  SetLength(Result, Length(pText));
  for VI := 1 to Length(pText) do
    Result[VI - 1] := if Ord(pText[VI]) > BYTE_MASK then Ord('?') else Ord(pText[VI]);
end;

function TDfmwBuffer.Output: TBytes;
var
  VEdit: TDfmwEdit;
  VDone: Integer;
  VOut: TBytesStream;
  VText: TBytes;
begin
  if Length(FEdits) = 0 then
    Exit(FBytes);
  VDone := 0;
  VOut := TBytesStream.Create;
  try
    for VEdit in SortedEdits do
    begin
      if VEdit.Pos < VDone then
        Fail('two changes edit the same text');
      VOut.WriteBuffer(FBytes, VDone, VEdit.Pos - VDone);
      VText := OneBytePerChar(VEdit.Text);
      VOut.WriteBuffer(VText, Length(VText));
      VDone := VEdit.Pos + VEdit.Len;
    end;
    VOut.WriteBuffer(FBytes, VDone, Length(FBytes) - VDone);
    Result := Copy(VOut.Bytes, 0, VOut.Size);
  finally
    VOut.Free;
  end;
end;

function TDfmwBuffer.BomLength: Integer;
begin
  Result := if StartsWithBytes(FBytes, UTF8_BOM) then Length(UTF8_BOM) else 0;
end;

function TDfmwBuffer.LineStart(pPos: Integer): Integer;
var
  VFirst: Integer;
begin
  Result := pPos;
  VFirst := BomLength;
  while (Result > VFirst) and (FBytes[Result - 1] not in [LF, CR]) do
    Dec(Result);
end;

{ The byte after the line end of the line pPos is on. }
function TDfmwBuffer.LineEnd(pPos: Integer): Integer;
begin
  Result := pPos;
  while (Result < Length(FBytes)) and (FBytes[Result] not in [LF, CR]) do
    Inc(Result);
  if (Result < Length(FBytes)) and (FBytes[Result] = CR) then
    Inc(Result);
  if (Result < Length(FBytes)) and (FBytes[Result] = LF) then
    Inc(Result);
end;

function TDfmwBuffer.IsBlank(pFrom, pTo: Integer): Boolean;
var
  VI: Integer;
begin
  Result := True;
  for VI := pFrom to pTo - 1 do
    if FBytes[VI] > LAST_BLANK then
      Exit(False);
end;

{ Raises unless the text pFrom..pTo has its lines to itself and the last of them has a line end. }
procedure TDfmwBuffer.CheckWholeLine(pFrom, pTo: Integer; const pWhat: string);
begin
  if not (IsBlank(LineStart(pFrom), pFrom) and IsBlank(pTo, LineEnd(pTo))) then
    Fail(pWhat + ' shares its line with other text');
  if EolAt(pTo) = '' then
    Fail(pWhat + ' is on a line without a line end');
end;

{ The line end of the line pPos is on; '' at the end of the file. }
function TDfmwBuffer.EolAt(pPos: Integer): string;
var
  VI: Integer;
begin
  Result := '';
  for VI := LineEnd(pPos) - 1 downto pPos do
    if FBytes[VI] in [LF, CR] then
      Result := Char(FBytes[VI]) + Result
    else
      Break;
end;

function TDfmwBuffer.IndentAt(pPos: Integer): string;
var
  VI, VStart: Integer;
begin
  VStart := LineStart(pPos);
  Result := StringOfChar(' ', pPos - VStart);
  for VI := VStart to pPos - 1 do
    if FBytes[VI] = TAB then
      Result[VI - VStart + 1] := #9;
end;
{ Bytes as text, one character per byte: offsets stay valid, only ASCII parts mean something. }
function TDfmwBuffer.Slice(pFrom, pTo: Integer): string;
var
  VI: Integer;
begin
  SetLength(Result, pTo - pFrom);
  for VI := pFrom to pTo - 1 do
    Result[VI - pFrom + 1] := Char(FBytes[VI]);
end;

{ ---- DFM ---- }

function IsBinaryDfm(const pBytes: TBytes): Boolean;
begin
  Result := StartsWithBytes(pBytes, [RESOURCE_BYTE]) or StartsWithBytes(pBytes, BINARY_SIGNATURE);
end;

{ The bracket that closes one; #0 for any other character. }
function CloserOf(pOpener: Char): Char;
begin
  case pOpener of
    '(': Result := ')';
    '[': Result := ']';
    '<': Result := '>';
    '{': Result := '}';
  else
    Result := #0;
  end;
end;
function IsWordByte(pByte: Byte): Boolean;
begin
  Result := (pByte >= FIRST_NON_ASCII) or CharInSet(Char(pByte), ['A'..'Z', 'a'..'z', '0'..'9', '_']);
end;

{ TDfmDocument }

constructor TDfmDocument.Create(const pBytes: TBytes; const pFileName: string);
begin
  if IsBinaryDfm(pBytes) then
    raise EDfmWriteError.Create(pFileName + ': a binary DFM is not written (make it text first: convert -i -t <file>)');
  inherited Create(pBytes, pFileName);
  FUtf8 := BomLength > 0; // as TParser: without a BOM the text is ANSI
  try
    DfmTextToBinary(pBytes);
  except
    on E: EDfmWriteError do
      Fail(E.Message);
  end;
  Parse;
end;

procedure TDfmDocument.SkipBlanks;
begin
  while (FPos < Length(Bytes)) and (Bytes[FPos] <= LAST_BLANK) do
    Inc(FPos);
end;

function TDfmDocument.At(pChar: Char): Boolean;
begin
  Result := (FPos < Length(Bytes)) and (Bytes[FPos] = Ord(pChar));
end;

{ A dotted identifier or a number; '' when the next byte starts none. }
function TDfmDocument.ReadWord: string;
var
  VStart: Integer;
begin
  VStart := FPos;
  while (FPos < Length(Bytes)) and (IsWordByte(Bytes[FPos]) or At('.')) do
    Inc(FPos);
  Result := Slice(VStart, FPos);
end;

{ A string value: quoted runs, #nnn and ` + ` continuations. }
procedure TDfmDocument.SkipQuoted;
var
  VAfter: Integer;
begin
  while FPos < Length(Bytes) do
    if At('''') then
    begin
      repeat
        Inc(FPos);
        if (FPos >= Length(Bytes)) or (Bytes[FPos] in [LF, CR]) then
          Fail('unterminated string');
      until At('''');
      Inc(FPos);
    end
    else if At('#') then
    begin
      Inc(FPos);
      ReadWord;
    end
    else
    begin
      VAfter := FPos;
      SkipBlanks;
      if not At('+') then
      begin
        FPos := VAfter;
        Exit;
      end;
      Inc(FPos);
      SkipBlanks;
    end;
end;

{ From after the opening bracket to the byte after the closing one. }
procedure TDfmDocument.SkipList(pClose: Char);
var
  VC: Char;
begin
  while FPos < Length(Bytes) do
  begin
    if At('''') or At('#') then
    begin
      SkipQuoted;
      Continue;
    end;
    VC := Char(Bytes[FPos]);
    Inc(FPos);
    if VC = pClose then
      Exit;
    if (pClose <> '}') and (CloserOf(VC) <> #0) then
      SkipList(CloserOf(VC));
  end;
  Fail('unterminated value');
end;

procedure TDfmDocument.SkipValue;
var
  VC: Char;
begin
  if FPos >= Length(Bytes) then
    Fail('a property without a value');
  VC := Char(Bytes[FPos]);
  if At('''') or At('#') then
    SkipQuoted
  else if CloserOf(VC) <> #0 then
  begin
    Inc(FPos);
    SkipList(CloserOf(VC));
  end
  else
    while (FPos < Length(Bytes)) and (Bytes[FPos] > LAST_BLANK) do
      Inc(FPos);
end;

procedure TDfmDocument.ReadHeader(const pKind: string; pStart, pParent: Integer);
var
  VObject: TDfmwObject;
begin
  VObject := Default(TDfmwObject);
  VObject.Kind := LowerCase(pKind);
  VObject.Parent := pParent;
  VObject.Start := pStart;
  VObject.ObjClass := ReadWord;
  VObject.HeaderEnd := FPos;
  SkipBlanks;
  if At(':') then
  begin
    Inc(FPos);
    SkipBlanks;
    VObject.Name := VObject.ObjClass;
    VObject.ObjClass := ReadWord;
    VObject.HeaderEnd := FPos;
    SkipBlanks;
  end;
  if At('[') then
  begin
    Inc(FPos);
    SkipList(']');
    VObject.HeaderEnd := FPos;
  end;
  FObjects := FObjects + [VObject];
end;

procedure TDfmDocument.ReadProp(const pName: string; pStart, pOwner: Integer);
var
  VProp: TDfmwProp;
begin
  if (pName = '') or (pOwner < 0) or (not At('=')) then
    Fail('unexpected text at byte ' + IntToStr(pStart));
  Inc(FPos);
  VProp.Name := pName;
  VProp.Start := pStart;
  VProp.EqualEnd := FPos;
  SkipBlanks;
  VProp.ValueStart := FPos;
  SkipValue;
  VProp.ValueEnd := FPos;
  FObjects[pOwner].Props := FObjects[pOwner].Props + [VProp];  // dl:ok index-possibly-out-of-range@9422 -- REVIEWED 2026-11-23 TT-DFMWRITE: Fail raises for pOwner below 0; the caller passes an index into FObjects
end;

procedure TDfmDocument.Parse;
var
  VWord: string;
  VStart, VOwner: Integer;
begin
  FPos := BomLength;
  VOwner := -1;
  SkipBlanks;
  while FPos < Length(Bytes) do
  begin
    VStart := FPos;
    VWord := ReadWord;
    SkipBlanks;
    if At('=') or ((VOwner < 0) and (Length(FObjects) > 0)) then
      ReadProp(VWord, VStart, VOwner)
    else if MatchText(VWord, BLOCK_KINDS) then
    begin
      ReadHeader(VWord, VStart, VOwner);
      VOwner := High(FObjects);  // dl:ok index-possibly-out-of-range@9a95 -- REVIEWED 2026-11-23 TT-DFMWRITE: VOwner is -1 or an index into FObjects, tested in the same condition
    end
    else if SameText(VWord, WORD_END) and (VOwner >= 0) then
    begin
      FObjects[VOwner].EndStart := VStart;
      FObjects[VOwner].Finish := VStart + Length(WORD_END);
      VOwner := FObjects[VOwner].Parent;
    end
    else
      ReadProp(VWord, VStart, VOwner);
    SkipBlanks;
  end;
  if (VOwner >= 0) or (Length(FObjects) = 0) then
    Fail('not a complete DFM');
end;

function TDfmDocument.FindObject(const pName, pParentName: string): Integer;
var
  VI: Integer;
begin
  Result := -1;
  for VI := 0 to High(FObjects) do
    if SameText(FObjects[VI].Name, pName) and ((pParentName = '')
      or ((FObjects[VI].Parent >= 0) and SameText(FObjects[FObjects[VI].Parent].Name, pParentName))) then
    begin
      if Result >= 0 then
        Fail('more than one component ' + pName);
      Result := VI;
    end;
end;

function IndexOfProp(const pObject: TDfmwObject; const pName: string): Integer;
var
  VI: Integer;
begin
  Result := -1;
  for VI := 0 to High(pObject.Props) do
    if SameText(pObject.Props[VI].Name, pName) then
      Exit(VI);
end;

{ Text of a quoted run; pRaw has one character per byte. }
function DecodeRun(const pRaw: string; pUtf8: Boolean): string;
var
  VI: Integer;
  VBytes: TBytes;
begin
  SetLength(VBytes, Length(pRaw));
  for VI := 1 to Length(pRaw) do
    VBytes[VI - 1] := Byte(Ord(pRaw[VI]) and BYTE_MASK);
  Result := if pUtf8 then TEncoding.UTF8.GetString(VBytes) else TEncoding.ANSI.GetString(VBytes);
end;

{ The string a literal stands for; pSource has one character per byte. }
function DecodeLiteral(const pSource: string; pUtf8: Boolean): string;
var
  VI, VStart: Integer;
  VText: TStringBuilder;
begin
  VText := TStringBuilder.Create;
  try
    VI := 1;
    while VI <= Length(pSource) do
    begin
      VStart := VI;
      Inc(VI);
      if pSource[VStart] = '#' then
      begin
        while (VI <= Length(pSource)) and CharInSet(pSource[VI], ['0'..'9', '$', 'A'..'F', 'a'..'f']) do
          Inc(VI);
        VText.Append(Char(StrToInt(Copy(pSource, VStart + 1, VI - VStart - 1))));
      end
      else if pSource[VStart] = '''' then
      begin
        VI := Pos('''', pSource, VI);
        VText.Append(DecodeRun(Copy(pSource, VStart + 1, VI - VStart - 1), pUtf8));
        Inc(VI);
        if (VI <= Length(pSource)) and (pSource[VI] = '''') then
          VText.Append(''''); // a doubled quote: the next run starts with it
      end;
    end;
    Result := VText.ToString;
  finally
    VText.Free;
  end;
end;

function IsStringLiteral(const pText: string): Boolean;
begin
  Result := (pText <> '') and CharInSet(pText[1], ['''', '#']);
end;

function DfmLiteralText(const pLiteral: string): string;
begin
  Result := Trim(pLiteral);
  if IsStringLiteral(Result) then
    Result := DecodeLiteral(Result, False);
end;

function TDfmDocument.TryProp(pObject: Integer; const pName: string; out pText: string): Boolean;
var
  VIdx: Integer;
begin
  pText := '';
  VIdx := IndexOfProp(FObjects[pObject], pName);  // dl:ok index-possibly-out-of-range@ee4a -- REVIEWED 2026-11-23 TT-DFMWRITE: an index into Objects from FindObject, documented; ApplyItem refuses -1
  Result := VIdx >= 0;
  if not Result then
    Exit;
  pText := Slice(FObjects[pObject].Props[VIdx].ValueStart, FObjects[pObject].Props[VIdx].ValueEnd);
  if IsStringLiteral(pText) then
    pText := DecodeLiteral(pText, FUtf8);
end;

function StreamRank(const pName: string; const pOrder: TArray<string>): Integer;
begin
  Result := IndexText(pName, pOrder);
  if Result < 0 then
    Result := MaxInt;
end;

{ Start of the line before which a new property goes. }
function TDfmDocument.InsertPosition(pObject: Integer; const pName: string; const pOrder: TArray<string>): Integer;
var
  VProp: TDfmwProp;
  VAfterStart, VAfterEnd, VRank: Integer;
begin
  VAfterStart := FObjects[pObject].Start;
  VAfterEnd := FObjects[pObject].HeaderEnd;
  VRank := StreamRank(pName, pOrder);
  for VProp in FObjects[pObject].Props do
    if StreamRank(VProp.Name, pOrder) <= VRank then
    begin
      VAfterStart := VProp.Start;
      VAfterEnd := VProp.ValueEnd;
    end;
  CheckWholeLine(VAfterStart, VAfterEnd, 'the text before ' + pName);
  Result := LineEnd(VAfterEnd);
end;

procedure TDfmDocument.SetProp(pObject: Integer; const pName, pLiteral: string; const pOrder: TArray<string>; pByteText: Boolean);
var
  VIdx: Integer;
  VProp: TDfmwProp;
  VEol, VText, VIndent: string;
begin
  VEol := EolAt(FObjects[pObject].HeaderEnd);  // dl:ok index-possibly-out-of-range@66a5 -- REVIEWED 2026-11-23 TT-DFMWRITE: an index into Objects from FindObject, documented; ApplyItem refuses -1
  VIndent := IndentAt(FObjects[pObject].Start);
  VText := pLiteral.Replace(CRLF, VEol + VIndent);
  if not (VText.StartsWith(' ') or VText.StartsWith(VEol)) then
    VText := ' ' + VText;
  VIdx := IndexOfProp(FObjects[pObject], pName);
  if VIdx < 0 then
    Edit(InsertPosition(pObject, pName, pOrder), 0, VIndent + STEP + pName + ' =' + VText + VEol, pByteText)
  else
  begin
    VProp := FObjects[pObject].Props[VIdx];
    Edit(VProp.EqualEnd, VProp.ValueEnd - VProp.EqualEnd, VText, pByteText);
  end;
end;

procedure TDfmDocument.RemoveProp(pObject: Integer; const pName: string);
var
  VIdx, VStart: Integer;
  VProp: TDfmwProp;
begin
  VIdx := IndexOfProp(FObjects[pObject], pName);  // dl:ok index-possibly-out-of-range@ee4a -- REVIEWED 2026-11-23 TT-DFMWRITE: an index into Objects from FindObject, documented; ApplyItem refuses -1
  if VIdx < 0 then
    Exit;
  VProp := FObjects[pObject].Props[VIdx];
  CheckWholeLine(VProp.Start, VProp.ValueEnd, pName);
  VStart := LineStart(VProp.Start);
  Edit(VStart, LineEnd(VProp.ValueEnd) - VStart, '');
end;

function DfmEditorText(const pProperties: string): string;
var
  VLine: string;
  VLines: TArray<string>;
begin
  VLines := nil;
  for VLine in pProperties.Replace(CRLF, Char(LF)).Split([Char(LF)]) do
    VLines := VLines + [TrimRight(VLine)];
  while (Length(VLines) > 0) and (VLines[High(VLines)] = '') do
    SetLength(VLines, High(VLines));
  Result := string.Join(CRLF, VLines);
end;

function IsEditorProp(const pName: string): Boolean;
begin
  Result := SameText(pName, PROP_EDITOR_CLASS) or StartsText(EDITOR_PREFIX, pName);
end;

function TDfmDocument.TryEditor(pObject: Integer; out pClassName, pProperties: string): Boolean;
var
  VProp: TDfmwProp;
  VIndent, VLine: string;
  VLines, VValue: TArray<string>;
  VI: Integer;
begin
  pClassName := '';
  pProperties := '';
  if (pObject < 0) or (pObject > High(FObjects)) then
    Exit(False);
  Result := TryProp(pObject, PROP_EDITOR_CLASS, pClassName);
  VLines := nil;
  for VProp in FObjects[pObject].Props do
    if StartsText(EDITOR_PREFIX, VProp.Name) then
    begin
      Result := True;
      VIndent := IndentAt(VProp.Start);
      VValue := DfmEditorText(Slice(VProp.Start, VProp.ValueEnd)).Split([CRLF]);
      for VI := 0 to High(VValue) do
      begin
        VLine := VValue[VI];
        if (VI > 0) and VLine.StartsWith(VIndent) then
          VLine := VLine.Substring(Length(VIndent));
        VLines := VLines + [VLine];
      end;
    end;
  pProperties := string.Join(CRLF, VLines);
end;

function DfmEditorBlock(const pClassName, pProperties: string): TArray<string>;
var
  VLine: string;
  VOpen: Boolean;
begin
  Result := nil;
  if (pClassName <> '') and not IsValidIdent(pClassName) then
    raise EDfmWriteError.Create('not an editor properties class name: ' + pClassName);
  if pClassName <> '' then
    Result := [PROP_EDITOR_CLASS + ' = ''' + pClassName + ''''];
  if DfmEditorText(pProperties) = '' then
    Exit;
  if pClassName = '' then
    raise EDfmWriteError.Create('editor properties without ' + PROP_EDITOR_CLASS);
  VOpen := False;
  for VLine in DfmEditorText(pProperties).Split([CRLF]) do
  begin
    if (VLine = '') or (if VLine[1] <= ' ' then not VOpen else not TRegEx.IsMatch(VLine, EDITOR_LINE, [roIgnoreCase])) then
      raise EDfmWriteError.Create('not a line of ' + EDITOR_PREFIX + '*: ' + Trim(VLine));
    VOpen := True;
    Result := Result + [VLine];
  end;
end;

procedure TDfmDocument.SetEditor(pObject: Integer; const pClassName, pProperties: string);
var
  VProp: TDfmwProp;
  VEol, VText, VIndent, VLine: string;
  VAt, VStart, VAfterStart, VAfterEnd: Integer;
begin
  if (pObject < 0) or (pObject > High(FObjects)) then
  begin
    Fail('no object ' + IntToStr(pObject));
    Exit; // Fail raises; the Exit states the bound for a reader
  end;
  VEol := EolAt(FObjects[pObject].HeaderEnd);
  if VEol = '' then
    Fail('no line end after the header of ' + FObjects[pObject].Name);
  VIndent := IndentAt(FObjects[pObject].Start) + STEP;
  VText := '';
  try
    for VLine in DfmEditorBlock(pClassName, pProperties) do
      VText := VText + VIndent + VLine + VEol;
  except
    on E: EDfmWriteError do
      Fail(E.Message);
  end;
  VAt := -1;
  VAfterStart := FObjects[pObject].Start;
  VAfterEnd := FObjects[pObject].HeaderEnd;
  for VProp in FObjects[pObject].Props do
    if IsEditorProp(VProp.Name) then
    begin
      CheckWholeLine(VProp.Start, VProp.ValueEnd, VProp.Name);
      VStart := LineStart(VProp.Start);
      if VAt < 0 then
        VAt := VStart;
      Edit(VStart, LineEnd(VProp.ValueEnd) - VStart, '');
    end
    else if (VAt < 0) and (MatchText(VProp.Name, BEFORE_EDITOR) or StartsText(BINDING_PREFIX, VProp.Name)) then
    begin
      VAfterStart := VProp.Start;
      VAfterEnd := VProp.ValueEnd;
    end;
  if VText = '' then
    Exit;
  if VAt < 0 then
  begin
    CheckWholeLine(VAfterStart, VAfterEnd, 'the text before ' + PROP_EDITOR_CLASS);
    VAt := LineEnd(VAfterEnd);
  end;
  Edit(VAt, 0, VText);
end;

{ Start of the line before which a new child goes. }
function TDfmDocument.ChildInsertPosition(pParent: Integer; const pSiblings: TArray<string>): Integer;
var
  VI, VLast, VNext: Integer;
begin
  VLast := -1;
  VNext := FObjects[pParent].EndStart;
  for VI := High(FObjects) downto pParent + 1 do
    if FObjects[VI].Parent = pParent then
    begin
      VNext := FObjects[VI].Start;
      if (VLast < 0) and MatchText(FObjects[VI].Name, pSiblings) then
        VLast := VI;
    end;
  if VLast >= 0 then
  begin
    CheckWholeLine(FObjects[VLast].EndStart, FObjects[VLast].Finish, 'the end of ' + FObjects[VLast].Name);
    Exit(LineEnd(FObjects[VLast].Finish));
  end;
  Result := LineStart(VNext);
  if not IsBlank(Result, VNext) then
    Fail('the text of ' + FObjects[pParent].Name + ' is not one item per line');
end;

procedure TDfmDocument.InsertChild(pParent: Integer; const pBlock, pSiblings: TArray<string>);
var
  VLine, VText, VIndent, VEol: string;
begin
  VText := '';
  VEol := EolAt(FObjects[pParent].HeaderEnd);  // dl:ok index-possibly-out-of-range@eec8 -- REVIEWED 2026-11-23 TT-DFMWRITE: an index into Objects from FindObject, documented; ApplyItem refuses -1
  if VEol = '' then
    Fail('no line end after the header of ' + FObjects[pParent].Name);
  VIndent := IndentAt(FObjects[pParent].Start) + STEP;
  for VLine in pBlock do
    VText := VText + VIndent + VLine + VEol;
  Edit(ChildInsertPosition(pParent, pSiblings), 0, VText);
end;

procedure TDfmDocument.RemoveObject(pObject: Integer);
var
  VStart: Integer;
begin
  CheckWholeLine(FObjects[pObject].EndStart, FObjects[pObject].Finish, 'the end of ' + FObjects[pObject].Name);  // dl:ok index-possibly-out-of-range@68ce -- REVIEWED 2026-11-23 TT-DFMWRITE: an index into Objects from FindObject, documented; ApplyItem refuses -1
  VStart := LineStart(FObjects[pObject].Start);
  if not IsBlank(VStart, FObjects[pObject].Start) then
    Fail(FObjects[pObject].Name + ' shares its line with other text');
  Edit(VStart, LineEnd(FObjects[pObject].Finish) - VStart, '');
end;

function TDfmDocument.ReferencesTo(const pName: string): TArray<string>;
var
  VObject: TDfmwObject;
  VProp: TDfmwProp;
  VValue: string;
begin
  Result := nil;
  for VObject in FObjects do
    if not SameText(VObject.Name, pName) then
      for VProp in VObject.Props do
      begin
        VValue := Slice(VProp.ValueStart, VProp.ValueEnd);
        if ContainsText(VValue, pName) and MatchText(pName, VValue.Split(REFERENCE_BREAKS)) then
          Result := Result + [VObject.Name + '.' + VProp.Name];
      end;
end;

{ The strings of one property; a word before `=` names the property of a collection item. }
procedure TDfmDocument.CollectStrings(pObject, pProp: Integer; pList: TList<TDfmwString>);
var
  VProp: TDfmwProp;
  VString: TDfmwString;
  VStart: Integer;
  VWord: string;
begin
  VProp := FObjects[pObject].Props[pProp];
  VString.ObjectIndex := pObject;
  VString.Prop := VProp.Name;
  VString.ItemProp := VProp.Name;
  FPos := VProp.ValueStart;
  while FPos < VProp.ValueEnd do
  begin
    VStart := FPos;
    VWord := ReadWord;
    if At('''') or At('#') then
    begin
      VStart := FPos;
      SkipQuoted;
      VString.Text := DecodeLiteral(Slice(VStart, FPos), FUtf8);
      pList.Add(VString);
    end
    else if VWord <> '' then
    begin
      SkipBlanks;
      if At('=') then
        VString.ItemProp := VWord;
    end
    else if FPos = VStart then
      Inc(FPos);
  end;
end;

function TDfmDocument.Strings: TArray<TDfmwString>;
var
  VI, VJ: Integer;
  VList: TList<TDfmwString>;
begin
  VList := TList<TDfmwString>.Create;
  try
    for VI := 0 to High(FObjects) do
      for VJ := 0 to High(FObjects[VI].Props) do
        if Bytes[FObjects[VI].Props[VJ].ValueStart] <> Ord('{') then
          CollectStrings(VI, VJ, VList);
    Result := VList.ToArray;
  finally
    VList.Free;
  end;
end;

{ TDfmUnitDocument }

constructor TDfmUnitDocument.Create(const pBytes: TBytes; const pFileName: string);
begin
  inherited Create(pBytes, pFileName);
  Tokenize;
end;

{ Moves pPos over a comment or directive that starts there. }
function TDfmUnitDocument.SkipComment(var pPos: Integer): Boolean;
var
  VTwo: string;
begin
  VTwo := Slice(pPos, if pPos + 1 < Length(Bytes) then pPos + 2 else pPos + 1);
  Result := VTwo.StartsWith('{') or (VTwo = '(*') or (VTwo = '//');
  if not Result then
    Exit;
  if VTwo = '//' then
    pPos := LineEnd(pPos)
  else if VTwo = '(*' then
  begin
    Inc(pPos, Length(VTwo));
    while (pPos + 1 < Length(Bytes)) and (Slice(pPos, pPos + 2) <> '*)') do
      Inc(pPos);
    Inc(pPos, Length(VTwo));
  end
  else
  begin
    while (pPos < Length(Bytes)) and (Bytes[pPos] <> Ord('}')) do
      Inc(pPos);
    Inc(pPos);
  end;
end;

{ IFDEF of the directive that starts at pStart; '' for a comment. }
function TDfmUnitDocument.DirectiveWord(pStart: Integer): string;
var
  VWord: Integer;
begin
  Result := '';
  VWord := pStart + (if Bytes[pStart] = Ord('{') then 1 else PAREN_COMMENT_LENGTH);
  if (Bytes[pStart] <> Ord('/')) and (VWord < Length(Bytes)) and (Bytes[VWord] = Ord(DIRECTIVE_MARK)) then
    Result := Slice(VWord + 1, SkipWord(VWord + 1));
end;
{ The conditional branches that are open at a position, one `start:branch` each. }
function TDfmUnitDocument.ConditionsAt(pPos: Integer): string;
var
  VComment: TDfmwToken;
  VOpen: TArray<string>;
begin
  VOpen := nil;
  for VComment in FConditionals do
    if VComment.Pos >= pPos then
      Break
    else if MatchText(VComment.Text, CONDITIONAL_OPENS) then
      VOpen := VOpen + [IntToStr(VComment.Pos)]
    else if Length(VOpen) = 0 then
      Continue
    else if MatchText(VComment.Text, CONDITIONAL_BRANCHES) then
      VOpen[High(VOpen)] := VOpen[High(VOpen)] + ':' + IntToStr(VComment.Pos)
    else if MatchText(VComment.Text, CONDITIONAL_CLOSES) then
      SetLength(VOpen, High(VOpen));
  Result := string.Join(' ', VOpen);
end;

{ True when a line at pPos is compiled whenever the class header and the end of its published section are. }
function TDfmUnitDocument.IsSafePlace(pHeader, pStop, pPos: Integer): Boolean;
var
  VComment: TDfmwToken;
  VHeader: string;
begin
  for VComment in FComments do
    if (VComment.Pos < pPos) and (pPos < VComment.Pos + VComment.Len) then
      Exit(False);
  VHeader := ConditionsAt(pHeader);
  Result := (ConditionsAt(pPos) = VHeader) and (ConditionsAt(pStop) = VHeader);
end;

{ The byte after the string literal at pPos (a multi-line literal starts with three or more quotes at a line end). }
function TDfmUnitDocument.SkipString(pPos: Integer): Integer;
var
  VQuotes: Integer;
begin
  VQuotes := 0;
  while (pPos + VQuotes < Length(Bytes)) and (Bytes[pPos + VQuotes] = QUOTE) do
    Inc(VQuotes);
  if (VQuotes >= MULTI_LINE_QUOTES) and Odd(VQuotes) and IsBlank(pPos + VQuotes, LineEnd(pPos)) then
  begin
    Result := LineEnd(pPos);
    while (Result < Length(Bytes)) and (not Slice(Result, LineEnd(Result)).TrimLeft.StartsWith(StringOfChar('''', VQuotes))) do
      Result := LineEnd(Result);
    while (Result < Length(Bytes)) and (Bytes[Result] <> QUOTE) do
      Inc(Result);
    Exit(Result + VQuotes);
  end;
  Result := pPos + 1;
  while (Result < Length(Bytes)) and (Bytes[Result] not in [QUOTE, LF, CR]) do
    Inc(Result);
  Inc(Result);
end;

{ The byte after the identifier or number at pPos, or after one symbol. }
function TDfmUnitDocument.SkipWord(pPos: Integer): Integer;
begin
  Result := pPos;
  while (Result < Length(Bytes)) and IsWordByte(Bytes[Result]) do
    Inc(Result);
  if Result = pPos then
    Inc(Result);
end;

procedure TDfmUnitDocument.Tokenize;
var
  VPos, VStart: Integer;
  VTokens, VComments: TList<TDfmwToken>;
  VToken: TDfmwToken;
begin
  VTokens := TList<TDfmwToken>.Create;
  VComments := TList<TDfmwToken>.Create;
  try
    VPos := BomLength;
    while VPos < Length(Bytes) do
    begin
      VStart := VPos;
      if Bytes[VPos] <= LAST_BLANK then
        Inc(VPos)
      else if SkipComment(VPos) then
      begin
        VToken.Pos := VStart;
        VToken.Len := VPos - VStart;
        VToken.Text := DirectiveWord(VStart);
        VComments.Add(VToken);
        if MatchText(VToken.Text, CONDITIONAL_OPENS) or MatchText(VToken.Text, CONDITIONAL_BRANCHES) or MatchText(VToken.Text, CONDITIONAL_CLOSES) then
          FConditionals := FConditionals + [VToken];
      end
      else
      begin
        VToken.Pos := VPos;
        VPos := if Bytes[VPos] = QUOTE then SkipString(VPos) else SkipWord(VPos);
        if VPos > Length(Bytes) then
          VPos := Length(Bytes);
        VToken.Len := VPos - VToken.Pos;
        VToken.Text := Slice(VToken.Pos, VPos);
        VTokens.Add(VToken);
      end;
    end;
    FTokens := VTokens.ToArray;
    FComments := VComments.ToArray;
  finally
    VComments.Free;
    VTokens.Free;
  end;
end;

{ Index of the `class` token of the class's full declaration, -1 = none. Raises for a second one. }
function TDfmUnitDocument.FindClassHeader(const pClass: string): Integer;
var
  VI: Integer;
begin
  Result := -1;
  for VI := 1 to High(FTokens) - 2 do
    if (FTokens[VI].Text = '=') and SameText(FTokens[VI - 1].Text, pClass) and SameText(FTokens[VI + 1].Text, 'class')
      and (FTokens[VI + 2].Text <> ';') then
    begin
      if Result >= 0 then
        Fail('class ' + pClass + ' is declared more than once (conditional compilation?)');
      Result := VI + 1;
    end;
end;

{ First token after `class`, `class(TForm, IFoo)` or `class sealed (...)`. }
function TDfmUnitDocument.AfterAncestors(pToken: Integer): Integer;
begin
  Result := pToken + 1;
  while (Result <= High(FTokens)) and MatchText(FTokens[Result].Text, ['sealed', 'abstract']) do
    Inc(Result);
  if (Result <= High(FTokens)) and (FTokens[Result].Text = '(') then
  begin
    while (Result <= High(FTokens)) and (FTokens[Result].Text <> ')') do
      Inc(Result);
    Inc(Result);
  end;
end;

{ One `A, B: TType;` at pToken; False at the end of the tokens. }
function TDfmUnitDocument.ReadDecl(var pToken: Integer; var pDecls: TArray<TDfmwDecl>): Boolean;
var
  VFirst, VColon, VI: Integer;
  VDecl: TDfmwDecl;
begin
  VFirst := pToken;
  while (pToken <= High(FTokens)) and (FTokens[pToken].Text <> ':') and (FTokens[pToken].Text <> ';') do
    Inc(pToken);
  VColon := pToken;  // dl:ok index-possibly-out-of-range@4f96 -- REVIEWED 2026-11-23 TT-DFMWRITE: the loop above bounds it: the routine exits when pToken is past High(FTokens), VColon is not above pToken
  VDecl := Default(TDfmwDecl);
  VDecl.Grouped := VColon > VFirst + 1;
  while (pToken <= High(FTokens)) and (FTokens[pToken].Text <> ';') do
    Inc(pToken);  // dl:ok index-possibly-out-of-range@8cb3 -- REVIEWED 2026-11-23 TT-DFMWRITE: the loop above bounds it: the routine exits when pToken is past High(FTokens), VColon is not above pToken
  Result := pToken <= High(FTokens);
  if not Result then
    Exit;
  VDecl.DeclClass := Slice(FTokens[VColon].Pos + 1, FTokens[pToken].Pos).Trim;
  VDecl.Start := FTokens[VFirst].Pos;
  VDecl.Finish := FTokens[pToken].Pos + 1;
  for VI := VFirst to VColon - 1 do
    if FTokens[VI].Text <> ',' then
    begin
      VDecl.Name := FTokens[VI].Text;
      pDecls := pDecls + [VDecl];
    end;
  Inc(pToken);
end;

{ The component declarations; pHeader = index of the `class` token, pStop = position of the first token after them. }
function TDfmUnitDocument.ReadSection(const pClass: string; out pHeader, pStop: Integer): TArray<TDfmwDecl>;
var
  VI: Integer;
begin
  Result := nil;
  pStop := Length(Bytes);
  pHeader := FindClassHeader(pClass);
  if pHeader < 0 then
    Fail('class ' + pClass + ' is not declared in the unit');
  VI := AfterAncestors(pHeader);
  if VI > High(FTokens) then
    Fail('class ' + pClass + ' is not complete');
  while (VI <= High(FTokens)) and (not MatchText(FTokens[VI].Text, MEMBER_STOPS)) do
    if SameText(FTokens[VI].Text, 'published') then
      Inc(VI)
    else if not ReadDecl(VI, Result) then
      Exit;
  if VI <= High(FTokens) then
    pStop := FTokens[VI].Pos;
end;

function TDfmUnitDocument.Declarations(const pClass: string): TArray<TDfmwDecl>;
var
  VHeader, VStop: Integer;
begin
  Result := ReadSection(pClass, VHeader, VStop);
end;

function TDfmUnitDocument.UsesAny(const pUnits: TArray<string>): Boolean;
var
  VToken: TDfmwToken;
  VNameStart: Integer;
begin
  Result := False;
  VNameStart := -1; // -1 = before the uses clause
  for VToken in FTokens do
    if SameText(VToken.Text, WORD_IMPLEMENTATION) then
      Exit
    else if VNameStart < 0 then
      VNameStart := if SameText(VToken.Text, 'uses') then VToken.Pos + VToken.Len else -1
    else if (VToken.Text = ',') or (VToken.Text = ';') then
    begin
      Result := MatchText(Slice(VNameStart, VToken.Pos).Trim, pUnits);
      if Result or (VToken.Text = ';') then
        Exit;
      VNameStart := VToken.Pos + VToken.Len;
    end;
end;

function TDfmUnitDocument.IsWordToken(pIndex: Integer): Boolean;
begin
  Result := InRange(pIndex, 0, High(FTokens)) and (FTokens[pIndex].Text <> '') and
    (CharInSet(FTokens[pIndex].Text[1], ['A'..'Z', 'a'..'z', '_', '&']));
end;

{ What the open parenthesis or bracket at pOpen makes of everything inside it: an argument list of a call that takes
  field names, a SQL.Add, or an index after a name (DataSet['X'], FieldValues['X'], Fields[..]['X']). }
function TDfmUnitDocument.OpenContext(pOpen: Integer): Integer;
var
  VBefore: string;
  VIndexedName: Boolean;
begin
  Result := STRING_PLAIN;
  if pOpen < 1 then
    Exit;
  VBefore := FTokens[pOpen - 1].Text;
  if FTokens[pOpen].Text = '[' then
  begin
    VIndexedName := IsWordToken(pOpen - 1) and not MatchText(VBefore, NO_INDEX_WORDS) and not MatchText(VBefore, STATEMENT_STOPS);
    if VIndexedName or MatchStr(VBefore, [')', ']', '^']) then
      Result := STRING_FIELD;
  end
  else if MatchText(VBefore, REFERENCE_CALLS) then
    Result := STRING_FIELD
  else if SameText(VBefore, 'Add') and (pOpen >= OFFSET_SQL_CALL) and SameText(FTokens[pOpen - 2].Text, '.')
    and SameText(FTokens[pOpen - OFFSET_SQL_CALL].Text, 'SQL') then
    Result := STRING_SQL;
end;

{ What the assignment whose colon is the token pColon gives its whole right-hand side: Prop := ..., SQL.Text := ... }
function TDfmUnitDocument.AssignContext(pColon: Integer): Integer;
begin
  Result := STRING_PLAIN;
  if pColon < OFFSET_ASSIGN_PROP then
    Exit;
  if MatchText(FTokens[pColon - OFFSET_ASSIGN_PROP].Text, REFERENCE_PROPS) then
    Result := STRING_FIELD
  else if SameText(FTokens[pColon - OFFSET_ASSIGN_PROP].Text, 'Text') and (pColon >= OFFSET_ASSIGN_SQL)
    and SameText(FTokens[pColon - OFFSET_ASSIGN_SQL].Text, 'SQL') then
    Result := STRING_SQL;
end;

{ The kind of reference the token at pIndex (a string, or the name of a constant) is part of: 0 = none, 1 = a field
  reference, 2 = a SQL text. The WHOLE expression counts (1.55 review #6): the walk goes back to the start of the statement,
  out through every parenthesis and bracket the token is inside; the first of them that takes field names decides, else the
  assignment the expression is the right-hand side of. A parenthesis that closed before the token is skipped. }
function TDfmUnitDocument.TokenContext(pIndex: Integer): Integer;
var
  VI, VDepth: Integer;
  VText: string;
begin
  Result := STRING_PLAIN;
  VDepth := 0;
  VI := Min(pIndex, Length(FTokens)) - 1;
  while (VI >= 0) and (Result = STRING_PLAIN) do
  begin
    VText := FTokens[VI].Text;
    if MatchText(VText, STATEMENT_STOPS) then
      Exit;
    if (VText = ')') or (VText = ']') then
      Inc(VDepth)
    else if ((VText = '(') or (VText = '[')) and (VDepth > 0) then
      Dec(VDepth)
    else if (VText = '(') or (VText = '[') then
      Result := OpenContext(VI)
    else if (VDepth = 0) and (VText = '=') and (VI >= 1) and (FTokens[VI - 1].Text = ':') then
      Exit(AssignContext(VI - 1));
    Dec(VI);
  end;
end;

{ The token that names the constant whose value the string token at pIndex is (`Name = 'x';`, `Name: string = 'x';`);
  -1 = the string is no constant. }
function TDfmUnitDocument.ConstName(pIndex: Integer): Integer;
begin
  Result := -1;
  if (pIndex < OFFSET_CONST) or (pIndex >= High(FTokens)) or (FTokens[pIndex + 1].Text <> ';') or (FTokens[pIndex - 1].Text <> '=') then
    Exit;
  if (pIndex >= OFFSET_TYPED_CONST) and (FTokens[pIndex - OFFSET_TYPED_CONST + 1].Text = ':') then
    Result := pIndex - OFFSET_TYPED_CONST
  else if FTokens[pIndex - OFFSET_CONST].Text <> ':' then
    Result := pIndex - OFFSET_CONST;
  if not IsWordToken(Result) then
    Result := -1;
end;

function TDfmUnitDocument.NamesInString(const pName: string): Boolean;
var
  VIndex, VUse, VConst: Integer;
  VWord, VParam: string;

  function Refers(pContext: Integer): Boolean;
  begin
    Result := ((pContext = STRING_FIELD) and TRegEx.IsMatch(FTokens[VIndex].Text, VWord, [roIgnoreCase])) or
      ((pContext = STRING_SQL) and TRegEx.IsMatch(FTokens[VIndex].Text, VParam, [roIgnoreCase]));
  end;

begin
  Result := False;
  VWord := '(?<!\w)' + TRegEx.Escape(pName) + '(?!\w)';
  VParam := ':(OLD_|NEW_)?' + TRegEx.Escape(pName) + '(?!\w)';
  for VIndex := 0 to High(FTokens) do
    if FTokens[VIndex].Text.StartsWith('''') and (TRegEx.IsMatch(FTokens[VIndex].Text, VWord, [roIgnoreCase]) or TRegEx.IsMatch(FTokens[VIndex].Text, VParam, [roIgnoreCase])) then
    begin
      if Refers(TokenContext(VIndex)) then
        Exit(True);
      { a constant: every place its name stands in }
      VConst := ConstName(VIndex);
      if VConst < 0 then
        Continue;
      for VUse := 0 to High(FTokens) do
        if (VUse <> VConst) and SameText(FTokens[VUse].Text, FTokens[VConst].Text) and Refers(TokenContext(VUse)) then
          Exit(True);
    end;
end;
function TDfmUnitDocument.Mentions(const pText: string): Integer;
var
  VToken: TDfmwToken;
begin
  Result := 0;
  for VToken in FTokens do
    if SameText(VToken.Text, pText) then
      Inc(Result);
end;

{ Raises when other code is on the lines of pStart..pFinish; a comment after it may be. }
procedure TDfmUnitDocument.CheckLineOfItsOwn(pStart, pFinish: Integer; const pName: string);
var
  VToken: TDfmwToken;
begin
  for VToken in FTokens do
    if ((VToken.Pos >= pFinish) and (VToken.Pos < LineEnd(pFinish))) or ((VToken.Pos < pStart) and (VToken.Pos >= LineStart(pStart))) then
      Fail('the declaration before ' + pName + ' shares its line with other code');
  if EolAt(pFinish) = '' then
    Fail('the declaration before ' + pName + ' is on a line without a line end');
end;

procedure TDfmUnitDocument.AddField(const pClass, pName, pFieldClass: string; const pAfter: TArray<string>);
var
  VDecls: TArray<TDfmwDecl>;
  VI, VPass, VHeader, VStop, VStart, VFinish: Integer;
  VIndent: string;
begin
  VDecls := ReadSection(pClass, VHeader, VStop);
  { the class header, when no declaration is a safe neighbour }
  VStart := FTokens[VHeader - 2].Pos;
  VI := AfterAncestors(VHeader) - 1;  // dl:ok index-possibly-out-of-range@d63d -- REVIEWED 2026-11-23 DFMWFIX: ReadSection raises when AfterAncestors is past the last token
  VFinish := FTokens[VI].Pos + FTokens[VI].Len;
  VIndent := if Length(VDecls) = 0 then IndentAt(VStart) + STEP else IndentAt(VDecls[0].Start);
  { the last named declaration wins over the last of all }
  for VPass := 0 to 1 do
    for VI := 0 to High(VDecls) do
      if ((VPass = 0) or MatchText(VDecls[VI].Name, pAfter)) and IsSafePlace(FTokens[VHeader].Pos, VStop, LineEnd(VDecls[VI].Finish)) then
      begin
        VStart := VDecls[VI].Start;
        VFinish := VDecls[VI].Finish;
        VIndent := IndentAt(VStart);
      end;
  if not IsSafePlace(FTokens[VHeader].Pos, VStop, LineEnd(VFinish)) then
    Fail('no place to declare ' + pName + ' that is outside a conditional ($IF..$ENDIF) or comment of ' + pClass);
  CheckLineOfItsOwn(VStart, VFinish, pName);
  Edit(LineEnd(VFinish), 0, VIndent + pName + ': ' + pFieldClass + ';' + EolAt(VFinish));
end;
procedure TDfmUnitDocument.RemoveField(const pClass, pName: string);
var
  VDecls: TArray<TDfmwDecl>;
  VIdx, VStart: Integer;
begin
  VDecls := Declarations(pClass);
  VIdx := IndexOfDecl(VDecls, pName);
  if VIdx < 0 then
    Exit;
  if VDecls[VIdx].Grouped then
    Fail('the declaration of ' + pName + ' shares its type with other fields');
  CheckWholeLine(VDecls[VIdx].Start, VDecls[VIdx].Finish, 'the declaration of ' + pName);
  VStart := LineStart(VDecls[VIdx].Start);
  Edit(VStart, LineEnd(VDecls[VIdx].Finish) - VStart, '');
end;

{ Where the routines of the unit end: the position of its final `end.`, or of the `begin` that end closes (a unit whose
  initialization is written `begin ... end.`). Blocks are paired from the top: begin / try / case / asm and the type
  bodies (record, class, object, interface with a body) each have an `end`; the `case` of a variant record has none. }
function TDfmUnitDocument.UnitCodeEnd: Integer;
var
  VStack: TArray<Integer>;
  VI, VAfter: Integer;
  VText: string;
  VOpens: Boolean;
begin
  Result := -1;
  VStack := nil;
  for VI := 0 to High(FTokens) do
  begin
    VText := FTokens[VI].Text;
    if SameText(VText, WORD_END) then
    begin
      if (VI < High(FTokens)) and (FTokens[VI + 1].Text = '.') then
      begin
        if Length(VStack) = 0 then
          Exit(FTokens[VI].Pos);
        if (Length(VStack) = 1) and SameText(FTokens[VStack[0]].Text, WORD_BEGIN) then
          Exit(FTokens[VStack[0]].Pos);
        Break;
      end;
      if Length(VStack) = 0 then
        Break;
      SetLength(VStack, Length(VStack) - 1);
      Continue;
    end;
    VOpens := MatchText(VText, BLOCK_STARTS);
    { a variant part: `case` directly inside a record }
    if VOpens and SameText(VText, 'case') and (Length(VStack) > 0) and SameText(FTokens[VStack[High(VStack)]].Text, WORD_RECORD) then
      VOpens := False;
    if (not VOpens) and SameText(VText, WORD_RECORD) then
      { every record has a body, but the generic constraint `<T: record>` }
      VOpens := (VI >= High(FTokens)) or not MatchStr(FTokens[VI + 1].Text, ['>', ',', ';', ')'])
    else if (not VOpens) and MatchText(VText, TYPE_BLOCK_STARTS) and (VI > 0) and ((FTokens[VI - 1].Text = '=') or SameText(FTokens[VI - 1].Text, 'packed')) then
    begin
      { `class;` `class(TBase);` `class of T` and `interface;` have no body }
      VAfter := AfterAncestors(VI);
      VOpens := (VAfter <= High(FTokens)) and (FTokens[VAfter].Text <> ';') and not SameText(FTokens[VAfter].Text, 'of');
    end;
    if VOpens then
      VStack := VStack + [VI];
  end;
  Fail('the blocks of the unit do not pair up to its final end.: the place for a new method cannot be told');
end;

procedure TDfmUnitDocument.AddMethod(const pClass, pName, pParams, pBody: string);
var
  VDecls: TArray<TDfmwDecl>;
  VHeader, VStop, VLine, VI, VImpl, VAt: Integer;
  VIndent, VEol, VHead: string;
begin
  VDecls := ReadSection(pClass, VHeader, VStop);
  if Mentions(pName) > 0 then
    Fail('the unit already has ' + pName);
  if VStop >= Length(Bytes) then
    Fail('class ' + pClass + ' is not complete');
  VLine := LineStart(VStop);
  if not IsBlank(VLine, VStop) then
    Fail('no line of its own to declare ' + pName + ' in ' + pClass);
  if not IsSafePlace(FTokens[VHeader].Pos, VStop, VLine) then
    Fail('no place to declare ' + pName + ' that is outside a conditional ($IF..$ENDIF) or comment of ' + pClass);
  VEol := EolAt(VStop);
  if VEol = '' then
    Fail('the class ' + pClass + ' ends on a line without a line end');
  VIndent := if Length(VDecls) > 0 then IndentAt(VDecls[0].Start) else IndentAt(FTokens[VHeader - 2].Pos) + STEP;
  for VI := 0 to High(FTokens) do
    if (FTokens[VI].Pos = VStop) and MatchText(FTokens[VI].Text, ['procedure', 'function', 'class', 'constructor', 'destructor', 'property']) then
      VIndent := IndentAt(VStop);
  VHead := 'procedure ' + pName + '(' + pParams + ');';
  Edit(VLine, 0, VIndent + VHead + VEol);
  { the method: before initialization / finalization, else before the final end. }
  VImpl := -1;
  VAt := -1;
  for VI := 0 to High(FTokens) do
    if SameText(FTokens[VI].Text, WORD_IMPLEMENTATION) then
      VImpl := VI
    else if (VImpl >= 0) and MatchText(FTokens[VI].Text, ['initialization', 'finalization']) then
    begin
      VAt := FTokens[VI].Pos;
      Break;
    end
    else if (VImpl >= 0) and SameText(FTokens[VI].Text, WORD_END) and (VI < High(FTokens)) and (FTokens[VI + 1].Text = '.') then
      VAt := UnitCodeEnd;
  if VAt < 0 then
    Fail('the unit has no implementation section with a final end.');
  VLine := LineStart(VAt);
  if not IsBlank(VLine, VAt) or (ConditionsAt(VAt) <> '') then
    Fail('no line of its own outside a conditional for the method ' + pName);
  Edit(VLine, 0, 'procedure ' + pClass + '.' + pName + '(' + pParams + ');' + VEol + 'begin' + VEol +
    pBody.Replace(#13#10, #10).Replace(#10, VEol) + WORD_END + ';' + VEol + VEol);
end;

{ ---- files ---- }

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result := (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

{ pName, or pName with a number when that file exists. }
function FreeName(const pName: string): string;
var
  VNumber: Integer;
begin
  Result := pName;
  VNumber := 0;
  while TFile.Exists(Result) do
  begin
    Inc(VNumber);
    Result := pName + '-' + IntToStr(VNumber);
  end;
end;

function BackupName(const pFile: string): string;
begin
  Result := FreeName(pFile + BACKUP_STAMP + FormatDateTime('yyyymmdd-hhnnss', Now));
end;

function SwapFile(const pFile, pNew, pBackup: string): Boolean;
begin
  Result := if Assigned(DfmwReplaceFileHook) then DfmwReplaceFileHook(pFile, pNew, pBackup)
    else ReplaceFile(PChar(pFile), PChar(pNew), PChar(pBackup), 0, nil, nil);
end;

{ Removes the files a replacement made, but not while the file itself is missing: they are its only copies then. }
procedure DropTemporary(const pFile, pNew, pOld: string);
begin
  if not TFile.Exists(pFile) then
    Exit;
  System.SysUtils.DeleteFile(pNew); // False when it took the place of pFile
  System.SysUtils.DeleteFile(pOld);
end;

{ Makes a file that does not exist (any more), whole or not at all. }
procedure CreateBytes(const pFile: string; const pBytes: TBytes);
var
  VNew: string;
  VError: Cardinal;
begin
  VNew := FreeName(pFile + NEW_FILE_STAMP);
  TFile.WriteAllBytes(VNew, pBytes);
  if RenameFile(VNew, pFile) then
    Exit;
  VError := GetLastError;
  System.SysUtils.DeleteFile(VNew); // the backup has the same bytes
  RaiseLastOSError(VError);
end;
{ Writes a new file beside the old one and puts it in its place: a stopped process never leaves half a file. With a name
  for the old file ReplaceFile never removes it; when it fails half way (ERROR_UNABLE_TO_MOVE_REPLACEMENT_2) the old file
  gets its own name back, or is made again from pOldBytes. }
procedure ReplaceBytes(const pFile: string; const pBytes, pOldBytes: TBytes);
var
  VNew, VOld: string;
  VError: Cardinal;
begin
  VNew := FreeName(pFile + NEW_FILE_STAMP);
  VOld := FreeName(pFile + OLD_FILE_STAMP);
  try
    TFile.WriteAllBytes(VNew, pBytes);
    if SwapFile(pFile, VNew, VOld) then
      Exit;
    VError := GetLastError;
    if not (TFile.Exists(pFile) or RenameFile(VOld, pFile)) then
      CreateBytes(pFile, pOldBytes);
    RaiseLastOSError(VError);
  finally
    DropTemporary(pFile, VNew, VOld);
  end;
end;


{ Raises when a file cannot be opened for writing, before anything is written. }
procedure CheckWritable(const pOutput: TDfmwOutput);
var
  VFile: TFileStream;
begin
  if not SameBytes(TFile.ReadAllBytes(pOutput.FileName), pOutput.OldBytes) then
    raise EDfmWriteError.Create('the file changed since it was read: ' + pOutput.FileName);
  try
    VFile := TFileStream.Create(pOutput.FileName, fmOpenReadWrite or fmShareDenyWrite);
    VFile.Free;
  except
    on E: EStreamError do
      raise EDfmWriteError.Create('the file cannot be written: ' + pOutput.FileName + ' (' + E.Message + ')');
  end;
end;

{ True when the file can be read and has the old bytes. }
function HasOldBytes(const pOutput: TDfmwOutput): Boolean;
begin
  try
    Result := SameBytes(TFile.ReadAllBytes(pOutput.FileName), pOutput.OldBytes);
  except
    on EInOutError do
      Result := False;
    on EStreamError do
      Result := False;
  end;
end;

{ Puts the old bytes back, whether the file exists or not; '' or what went wrong. }
function Restore(const pOutput: TDfmwOutput): string;
begin
  Result := '';
  try
    if not TFile.Exists(pOutput.FileName) then
      CreateBytes(pOutput.FileName, pOutput.OldBytes)
    else if not HasOldBytes(pOutput) then
      ReplaceBytes(pOutput.FileName, pOutput.OldBytes, pOutput.OldBytes);
  except
    on E: Exception do
      Result := if HasOldBytes(pOutput) then '' else '; NOT restored (use its backup): ' + pOutput.FileName + ' (' + E.Message + ')';
  end;
end;


{ Restores pOutputs[0..pLast]; says so when every file has its old bytes. }
function RestoreAll(const pOutputs: TArray<TDfmwOutput>; pLast: Integer): string;
var
  VI: Integer;
  VStates: TArray<string>;
begin
  VStates := nil;
  for VI := 0 to pLast do
    VStates := VStates + [Restore(pOutputs[VI])];
  Result := string.Join('', VStates);
  if Result = '' then
    Result := ' -- undone';
end;

{ Writes all files or none: a failure restores those already written. }
procedure WriteAll(const pOutputs: TArray<TDfmwOutput>; const pBackups: TArray<string>);
var
  VI: Integer;
begin
  for VI := 0 to High(pOutputs) do
    try
      ReplaceBytes(pOutputs[VI].FileName, pOutputs[VI].NewBytes, pOutputs[VI].OldBytes);
    except
      on E: Exception do
        raise EDfmWriteError.Create('the write of ' + pOutputs[VI].FileName + ' failed: ' + E.Message + RestoreAll(pOutputs, VI)
          + '; ' + string.Join('; ', pBackups));
    end;
end;

function WriteOutputs(const pOutputs: TArray<TDfmwOutput>): TArray<string>;
var
  VOutput: TDfmwOutput;
begin
  Result := nil;
  for VOutput in pOutputs do
    CheckWritable(VOutput);
  for VOutput in pOutputs do
  begin
    Result := Result + [BackupName(VOutput.FileName)];
    TFile.WriteAllBytes(Result[High(Result)], VOutput.OldBytes);
  end;
  WriteAll(pOutputs, Result);
end;

end.
