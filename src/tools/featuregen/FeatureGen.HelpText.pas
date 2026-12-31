unit FeatureGen.HelpText;

{ P7 -- the verb reference of `drag-lint --help`, generated from the registry.

  Emits src\cli\DRagLint.CLI.HelpText.pas (one procedure, WriteVerbReference,
  one Writeln per line, 7-bit ASCII).

  Every public cli surface that carries a frozen block (helpOrder + help, seeded
  by `featuregen import-help --blocks`) contributes that block VERBATIM, in
  helpOrder. The reference is therefore byte-identical to the hand-written
  banner it replaced, which keeps every entry's surface hash (it hashes the
  verb's --help block) unchanged. A public surface with no block (a verb added
  after the freeze) is appended as its usage line, its pitfalls and a pointer
  to its feature page, unless a block already shows that usage line.
  The last block of a verb ends with the options of its surfaces (flags) that
  no line of the verb names (2.12).
  The hand-written COMMON QUESTIONS table stays in DRagLint.CLI.pas. }

interface

uses
  FeatureGen.Model;

const
  /// <summary>Registry-relative path of the generated unit.</summary>
  HELPTEXT_UNIT_PATH = 'src\cli\DRagLint.CLI.HelpText.pas';

type
  /// <summary>One public cli surface as a sortable row of the verb reference.</summary>
  TRow = record
    Id: string;
    Verb: string;
    Sub: string;
    Order: Double;
    EntryIndex: Integer;
    SurfaceIndex: Integer;
  end;

  /// <summary>One line of the verb reference with the entry it comes from.</summary>
  THelpLine = record
    Text: string;
    /// <summary>The verb whose block holds the line.</summary>
    Verb: string;
    /// <summary>Index into TRegistry.Entries.</summary>
    EntryIndex: Integer;
  end;

/// <summary>Total order of the verb-reference rows.</summary>
/// <param name="pA">First row.</param>
/// <param name="pB">Second row.</param>
/// <returns>Negative, zero or positive. Blocks (Order &gt; 0) first by Order, equal Order by entry Id (ordinal compare), then Verb, Sub, EntryIndex, SurfaceIndex; blockless rows by Verb, Sub, Id, EntryIndex, SurfaceIndex.</returns>
/// <remarks>TList.Sort is unstable; a tie on Order alone would let the generated block order flip between builds.</remarks>
function CompareRows(const pA, pB: TRow): Integer;

/// <summary>The lines of the generated verb reference, each with the entry it comes from.</summary>
/// <param name="pReg">Loaded registry.</param>
/// <returns>The lines of VerbReferenceLines, in the same order.</returns>
function VerbReferenceRows(const pReg: TRegistry): TArray<THelpLine>;

/// <summary>The lines of the generated verb reference, without Pascal quoting.</summary>
/// <param name="pReg">Loaded registry.</param>
/// <returns>Blocks in helpOrder, then blockless surfaces in verb order.</returns>
/// <remarks>Internal, planned and removed entries are skipped: they are not part of the public surface.</remarks>
function VerbReferenceLines(const pReg: TRegistry): TArray<string>;

/// <summary>The "Flag aliases:" section of --help, without Pascal quoting (docs\CLI-FLAG-ALIASES.md).</summary>
/// <param name="pAliases">Rows of features\flag-aliases.json.</param>
/// <returns>A header line, three lines of policy, one row per canonical flag (`  --canonical  also: --a, --b`) and a blank line; an empty array when pAliases is empty.</returns>
/// <remarks>The header matches the --help section-header shape (a capitalised word run ending in a colon), so the flag/verb scanners stop the last verb block there; the rows are the only --help lines allowed to name an alias.</remarks>
function FlagAliasLines(const pAliases: TArray<TFlagAlias>): TArray<string>;

/// <summary>The flag alias table as Markdown, for the CLI reference pages and the docs\AI-USAGE.md flag-aliases block.</summary>
/// <param name="pAliases">Rows of features\flag-aliases.json.</param>
/// <param name="pHeading">True prefixes a "## Flag aliases" heading (the CLI reference pages).</param>
/// <returns>A sentence of policy and a canonical / aliases / why table, LF line ends; '' when pAliases is empty.</returns>
function FlagAliasesMarkdown(const pAliases: TArray<TFlagAlias>; pHeading: Boolean): string;

/// <summary>The Writeln statement(s) that print pLine.</summary>
/// <param name="pLine">One help line, raw (quotes not yet doubled).</param>
/// <returns>One Writeln with one quoted literal; a line over MAX_LITERAL_CHUNK becomes a concatenation of literals, one per source line, each break placed just AFTER a space so no flag name or word is split between two literals (a hard break only when a 800-character window holds no space).</returns>
/// <remarks>Concatenating the literals (with doubled quotes undone) gives pLine exactly.</remarks>
function WriteLnStatement(const pLine: string): string;

/// <summary>The complete text of src\cli\DRagLint.CLI.HelpText.pas for pReg (LF line ends; the output writer converts to CRLF).</summary>
/// <param name="pReg">Loaded registry.</param>
/// <remarks>Emits WriteVerbReference, WriteFlagAliases (the "Flag aliases:" section, FlagAliasLines) and WriteVerbHelp.</remarks>
function RenderHelpTextUnit(const pReg: TRegistry): string;

implementation

uses
  System.SysUtils
  , System.Math
  , System.RegularExpressions
  , System.Generics.Collections
  , System.Generics.Defaults;

const
  USAGE_INDENT = '  ';
  NOTE_INDENT = '       ';

function IsPublic(const pEntry: TFeatureEntry): Boolean;
begin
  Result := not (SameText(pEntry.Status, 'internal') or SameText(pEntry.Status, 'planned') or (pEntry.RemovedIn <> ''));
end;

{ Whitespace-insensitive form of a help line, for "is this usage line already shown". }
function Squeezed(const pLine: string): string;
begin
  Result := Trim(TRegEx.Replace(pLine, '\s+', ' '));
end;

function CompareRows(const pA, pB: TRow): Integer;
begin
  if (pA.Order > 0) and (pB.Order > 0) then
  begin
    Result := CompareValue(pA.Order, pB.Order);
    if Result = 0 then
      Result := CompareStr(pA.Id, pB.Id);
  end
  else if (pA.Order > 0) <> (pB.Order > 0) then
  begin
    if pA.Order > 0 then
      Exit(-1)
    else
      Exit(1);
  end
  else
  begin
    Result := CompareStr(pA.Verb, pB.Verb);
    if Result = 0 then
      Result := CompareStr(pA.Sub, pB.Sub);
    if Result = 0 then
      Result := CompareStr(pA.Id, pB.Id);
  end;
  if Result = 0 then
    Result := CompareStr(pA.Verb, pB.Verb);
  if Result = 0 then
    Result := CompareStr(pA.Sub, pB.Sub);
  if Result = 0 then
    Result := pA.EntryIndex - pB.EntryIndex;
  if Result = 0 then
    Result := pA.SurfaceIndex - pB.SurfaceIndex;
end;

function PublicRows(const pReg: TRegistry): TArray<TRow>;
var
  lList: TList<TRow>;
  lE, lS: Integer;
  lRow: TRow;
begin
  lList := TList<TRow>.Create;
  try
    for lE := 0 to High(pReg.Entries) do
    begin
      if not IsPublic(pReg.Entries[lE]) then
        Continue;
      for lS := 0 to High(pReg.Entries[lE].Surfaces) do
        if SameText(pReg.Entries[lE].Surfaces[lS].Kind, 'cli') and (pReg.Entries[lE].Surfaces[lS].Usage <> '') then
        begin
          lRow.Id := pReg.Entries[lE].Id;
          lRow.Verb := pReg.Entries[lE].Surfaces[lS].Verb;
          lRow.Sub := pReg.Entries[lE].Surfaces[lS].Sub;
          lRow.Order := 0;
          if Length(pReg.Entries[lE].Surfaces[lS].Help) > 0 then
            lRow.Order := pReg.Entries[lE].Surfaces[lS].HelpOrder;
          lRow.EntryIndex := lE;
          lRow.SurfaceIndex := lS;
          lList.Add(lRow);
        end;
    end;
    lList.Sort(TComparer<TRow>.Construct(CompareRows));
    Result := lList.ToArray;
  finally
    lList.Free;
  end;
end;

{ The options of pVerb that its help does not name yet, one line each: name, argument, meaning. The registry is the one table of
  options, so an option that is added there cannot be missing in --help. }
function FurtherOptionLines(const pReg: TRegistry; const pVerb, pShown: string): TArray<string>;
begin
  Result := nil;
  var lKnown := TDictionary<string, Boolean>.Create;
  try
    for var lM: TMatch in TRegEx.Matches(pShown, '--?[A-Za-z][A-Za-z0-9-]*') do
      lKnown.AddOrSetValue(lM.Value, True);
    for var lAlias in pReg.FlagAliases do
      for var lName in lAlias.Aliases do
        lKnown.AddOrSetValue(lName, True); { the section "Flag aliases" names them }
    for var lE in pReg.Entries do
      if IsPublic(lE) then
        for var lS in lE.Surfaces do
          if SameText(lS.Kind, 'cli') and (lS.Verb = pVerb) then
            for var lF in lS.Flags do
            begin
              var lPlain := lF.Name.Split(['[', '='])[0]; { --reparent-interfaced[=norefcount] }
              if lKnown.ContainsKey(lPlain) then
                Continue;
              lKnown.Add(lPlain, True);
              var lLine := NOTE_INDENT + lF.Name + (if lF.Arg <> '' then ' ' + lF.Arg else '');
              Result := Result + [if lF.Summary <> '' then lLine + '   ' + lF.Summary else lLine];
            end;
  finally
    lKnown.Free;
  end;
  if Result <> nil then
    Result := [NOTE_INDENT + 'further options:'] + Result;
end;

{ The verb a usage line is about; pElse for any other line. }
function VerbOfLine(const pLine, pElse: string): string;
begin
  var lM := TRegEx.Match(pLine, '^  drag-lint ([a-z][a-z0-9-]*)');
  Result := if lM.Success then lM.Groups[1].Value else pElse;
end;

function VerbReferenceRows(const pReg: TRegistry): TArray<THelpLine>;
var
  lLines: TList<THelpLine>;
  lShown: TDictionary<string, Boolean>;
  lRow: TRow;

  procedure Add(const pText: string);
  begin
    var lNew: THelpLine;
    lNew.Text := pText;
    lNew.Verb := lRow.Verb;
    lNew.EntryIndex := lRow.EntryIndex;
    lLines.Add(lNew);
    lShown.AddOrSetValue(Squeezed(pText), True);
  end;

begin
  lLines := TList<THelpLine>.Create;
  lShown := TDictionary<string, Boolean>.Create;
  var lOfVerb := TDictionary<string, string>.Create; { verb -> all it shows }
  var lLast := TDictionary<string, Integer>.Create;  { verb -> its last line }
  try
    for lRow in PublicRows(pReg) do
    begin
      if lRow.Order > 0 then
      begin
        for var lLine in pReg.Entries[lRow.EntryIndex].Surfaces[lRow.SurfaceIndex].Help do
          Add(lLine);
        Continue;
      end;
      var lE := pReg.Entries[lRow.EntryIndex];
      var lUsage := USAGE_INDENT + lE.Surfaces[lRow.SurfaceIndex].Usage;
      if lShown.ContainsKey(Squeezed(lUsage)) then
        Continue;
      Add(lUsage);
      for var lPit in lE.Pitfalls do
        Add(NOTE_INDENT + '^ ' + lPit);
      if lE.WikiPage <> '' then
        Add(NOTE_INDENT + 'see wiki page: ' + lE.WikiPage);
    end;
    { A block can hold a usage line of another verb: the lines below that one belong to the other verb. }
    var lOwners: TArray<string>;
    SetLength(lOwners, lLines.Count);
    for var lI := 0 to lLines.Count - 1 do
    begin
      var lSameBlock := (lI > 0) and (lLines[lI].Verb = lLines[lI - 1].Verb);
      lOwners[lI] := VerbOfLine(lLines[lI].Text, if lSameBlock then lOwners[lI - 1] else lLines[lI].Verb);
      var lText: string;
      if not lOfVerb.TryGetValue(lOwners[lI], lText) then
        lText := '';
      lOfVerb.AddOrSetValue(lOwners[lI], lText + lLines[lI].Text + #10);
      lLast.AddOrSetValue(lOwners[lI], lI);
    end;
    Result := nil;
    for var lI := 0 to lLines.Count - 1 do
    begin
      Result := Result + [lLines[lI]];
      if lLast[lOwners[lI]] <> lI then
        Continue;
      for var lText in FurtherOptionLines(pReg, lOwners[lI], lOfVerb[lOwners[lI]]) do
      begin
        var lNew := lLines[lI];
        lNew.Text := lText;
        Result := Result + [lNew];
      end;
    end;
  finally
    lLast.Free;
    lOfVerb.Free;
    lShown.Free;
    lLines.Free;
  end;
end;

function VerbReferenceLines(const pReg: TRegistry): TArray<string>;
var
  lRows: TArray<THelpLine>;
  lI: Integer;
begin
  lRows := VerbReferenceRows(pReg);
  SetLength(Result, Length(lRows));
  for lI := 0 to High(lRows) do
    Result[lI] := lRows[lI].Text;
end;

const
  /// <summary>Longest raw chunk of one Writeln literal; dcc refuses a source line over 1023 characters (F2069).</summary>
  MAX_LITERAL_CHUNK = 800;

{ One Writeln statement for pLine; a long line becomes a concatenation of quoted chunks, one per source line. }
function WriteLnStatement(const pLine: string): string;
var
  lPos, lLen, lCut: Integer;
begin
  if Length(pLine) <= MAX_LITERAL_CHUNK then
    Exit('  Writeln(''' + pLine.Replace('''', '''''') + ''');'#10);
  Result := '  Writeln(';
  lPos := 1;
  while lPos <= Length(pLine) do
  begin
    if lPos > 1 then
      Result := Result + ' +'#10'    ';
    lLen := MAX_LITERAL_CHUNK;
    if lPos + lLen - 1 < Length(pLine) then
    begin
      { break just after the last space of the window so no flag name or word is split; hard break only when the window holds no space }
      lCut := lLen;
      while (lCut > 1) and (pLine[lPos + lCut - 1] <> ' ') do
        Dec(lCut);
      if lCut > 1 then
        lLen := lCut;
    end;
    Result := Result + '''' + Copy(pLine, lPos, lLen).Replace('''', '''''') + '''';
    Inc(lPos, lLen);
  end;
  Result := Result + ');'#10;
end;
{ WriteVerbHelp: one branch per public verb, with the lines the verb reference has for it. }
function RenderVerbHelpFunction(const pReg: TRegistry): string;
begin
  var lSb := TStringBuilder.Create;
  var lVerbs := TList<string>.Create;
  try
    var lLines := VerbReferenceRows(pReg);
    for var lLine in lLines do
      if not lVerbs.Contains(lLine.Verb) then
        lVerbs.Add(lLine.Verb);
    lSb.Append('function WriteVerbHelp(const pVerb: string): Boolean;'#10);
    lSb.Append('begin'#10);
    lSb.Append('  Result := True;'#10);
    for var lVerb in lVerbs do
    begin
      lSb.Append('  if pVerb = ''' + lVerb.Replace('''', '''''') + ''' then'#10);
      lSb.Append('  begin'#10);
      for var lLine in lLines do
        if lLine.Verb = lVerb then
          lSb.Append('  ' + WritelnStatement(lLine.Text));
      lSb.Append('    Exit;'#10);
      lSb.Append('  end;'#10);
    end;
    lSb.Append('  Result := False;'#10);
    lSb.Append('end;'#10#10);
    Result := lSb.ToString;
  finally
    lVerbs.Free;
    lSb.Free;
  end;
end;

{ VerbOptions: the options of every cli surface, internal ones too, in the order of the registry. }
function RenderVerbOptionsFunction(const pReg: TRegistry): string;
const
  OPTIONS_PER_LINE = 6;
begin
  var lOf := TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  var lVerbs := TList<string>.Create;
  var lSb := TStringBuilder.Create;
  try
    for var lE in pReg.Entries do
      for var lS in lE.Surfaces do
        if SameText(lS.Kind, 'cli') then
        begin
          var lList: TList<string>;
          if not lOf.TryGetValue(lS.Verb, lList) then
          begin
            lList := TList<string>.Create;
            lOf.Add(lS.Verb, lList);
            lVerbs.Add(lS.Verb);
          end;
          for var lF in lS.Flags do
            if not lList.Contains(lF.Name) then
              lList.Add(lF.Name);
        end;
    lVerbs.Sort(TComparer<string>.Construct(CompareStr));
    lSb.Append('function VerbOptions(const pName: string): TArray<string>;'#10'begin'#10'  Result := nil;'#10);
    for var lVerb in lVerbs do
    begin
      var lList := lOf[lVerb];
      if lList.Count = 0 then
        Continue;
      lSb.Append('  if pName = ''' + lVerb + ''' then'#10'    Result := [');
      for var lI := 0 to lList.Count - 1 do
      begin
        if lI > 0 then
          lSb.Append(if lI mod OPTIONS_PER_LINE = 0 then ','#10'      ' else ', ');
        lSb.Append('''' + lList[lI].Replace('''', '''''') + '''');
      end;
      lSb.Append('];'#10);
    end;
    lSb.Append('end;'#10#10);
    Result := lSb.ToString;
  finally
    lSb.Free;
    lVerbs.Free;
    lOf.Free;
  end;
end;

{ ValueOptions: every option that takes a value in at least one cli surface, sorted. }
function RenderValueOptionsFunction(const pReg: TRegistry): string;
const
  OPTIONS_PER_LINE = 6;
begin
  var lNames := TList<string>.Create;
  var lSb := TStringBuilder.Create;
  try
    for var lE in pReg.Entries do
      for var lS in lE.Surfaces do
        if SameText(lS.Kind, 'cli') then
          for var lF in lS.Flags do
            if (lF.Arg <> '') and not lNames.Contains(lF.Name) then
              lNames.Add(lF.Name);
    lNames.Sort(TComparer<string>.Construct(CompareStr));
    lSb.Append('function ValueOptions: TArray<string>;'#10'begin'#10'  Result := [');
    for var lI := 0 to lNames.Count - 1 do
    begin
      if lI > 0 then
        lSb.Append(if lI mod OPTIONS_PER_LINE = 0 then ','#10'    ' else ', ');
      lSb.Append('''' + lNames[lI].Replace('''', '''''') + '''');
    end;
    lSb.Append('];'#10'end;'#10#10);
    Result := lSb.ToString;
  finally
    lSb.Free;
    lNames.Free;
  end;
end;

const
  /// <summary>Column the "also:" of an alias row starts after (the longest canonical flag plus a gap).</summary>
  ALIAS_CANON_WIDTH = 22;

function FlagAliasLines(const pAliases: TArray<TFlagAlias>): TArray<string>;
var
  lA: TFlagAlias;
begin
  Result := nil;
  if Length(pAliases) = 0 then
    Exit;
  Result := ['Flag aliases:',
    '  Every verb line above names the CANONICAL spelling of a flag. Each alias below is accepted',
    '  wherever its canonical flag is and means exactly the same, so scripts that use one keep',
    '  working; write the canonical spelling.'];
  for lA in pAliases do
    Result := Result + [USAGE_INDENT + lA.Canonical.PadRight(ALIAS_CANON_WIDTH) + ' also: ' + string.Join(', ', lA.Aliases)];
  Result := Result + [''];
end;

function FlagAliasesMarkdown(const pAliases: TArray<TFlagAlias>; pHeading: Boolean): string;
var
  lA: TFlagAlias;
  lSb: TStringBuilder;
begin
  if Length(pAliases) = 0 then
    Exit('');
  lSb := TStringBuilder.Create;
  try
    if pHeading then
      lSb.Append('## Flag aliases'#10#10);
    lSb.Append('A verb''s usage line names the canonical flag only. Each alias is accepted wherever its canonical flag is and means '
      + 'exactly the same, so scripts that use one keep working; write the canonical spelling. `drag-lint --help` lists them '
      + 'in its "Flag aliases:" section. Policy: `docs/CLI-FLAG-ALIASES.md`.'#10#10);
    lSb.Append('| Canonical | Aliases | Why |'#10'|---|---|---|'#10);
    for lA in pAliases do
      lSb.Append('| `' + lA.Canonical + '` | `' + string.Join('`, `', lA.Aliases) + '` | ' + lA.Reason + ' |'#10);
    lSb.Append(#10);
    Result := lSb.ToString;
  finally
    lSb.Free;
  end;
end;

function RenderHelpTextUnit(const pReg: TRegistry): string;
var
  lSb: TStringBuilder;
  lLine: string;
begin
  lSb := TStringBuilder.Create;
  try
    lSb.Append('unit DRagLint.CLI.HelpText;'#10#10);
    lSb.Append('{ GENERATED by featuregen from features\entries -- do not edit; run featuregen build --all.'#10);
    lSb.Append('  Excluded from lint by exclude_paths in drag-lint-lint.json: a dl:ok hash is bound to the routine length, which follows the verb count.'#10);
    lSb.Append('  The verb reference of drag-lint --help (P7). COMMON QUESTIONS stays in DRagLint.CLI.pas. }'#10#10);
    lSb.Append('interface'#10#10);
    lSb.Append('/// <summary>Writes the generated verb reference of --help to standard output.</summary>'#10);
    lSb.Append('procedure WriteVerbReference;'#10#10);
    lSb.Append('/// <summary>Writes the "Flag aliases:" section of --help (features\flag-aliases.json; policy docs\CLI-FLAG-ALIASES.md).</summary>'#10);
    lSb.Append('procedure WriteFlagAliases;'#10#10);
    lSb.Append('/// <summary>Writes the own help of one verb: its lines of the verb reference.</summary>'#10);
    lSb.Append('/// <param name="pVerb">Verb name, e.g. menu-tree.</param>'#10);
    lSb.Append('/// <returns>True when the registry carries help lines for pVerb (and they were written); False writes nothing.</returns>'#10);
    lSb.Append('function WriteVerbHelp(const pVerb: string): Boolean;'#10#10);
    lSb.Append('/// <summary>The options of a verb, from the flags of its registry surfaces.</summary>'#10);
    lSb.Append('/// <param name="pName">Verb name, e.g. font-report.</param>'#10);
    lSb.Append('/// <returns>--db, --json, ...; empty for a verb without options and for a name that is no verb.</returns>'#10);
    lSb.Append('function VerbOptions(const pName: string): TArray<string>;'#10#10);
    lSb.Append('/// <summary>The options that take a value, from the flags of all registry surfaces.</summary>'#10);
    lSb.Append('/// <returns>--db, --members, ...; an option that takes one in some verbs only is among them.</returns>'#10);
    lSb.Append('function ValueOptions: TArray<string>;'#10#10);
    lSb.Append('implementation'#10#10);
    lSb.Append('procedure WriteVerbReference;'#10);
    lSb.Append('begin'#10);
    for lLine in VerbReferenceLines(pReg) do
      lSb.Append(WritelnStatement(lLine));
    lSb.Append('end;'#10#10);
    lSb.Append('procedure WriteFlagAliases;'#10);
    lSb.Append('begin'#10);
    for lLine in FlagAliasLines(pReg.FlagAliases) do
      lSb.Append(WritelnStatement(lLine));
    lSb.Append('end;'#10#10);
    lSb.Append(RenderVerbHelpFunction(pReg));
    lSb.Append(RenderVerbOptionsFunction(pReg));
    lSb.Append(RenderValueOptionsFunction(pReg));
    lSb.Append('end.'#10);
    Result := lSb.ToString;
  finally
    lSb.Free;
  end;
end;

end.
