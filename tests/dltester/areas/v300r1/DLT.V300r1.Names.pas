unit DLT.V300r1.Names;

/// <summary>2.10 R1: what a name means: an ancestor that is a type alias, a class whose name another unit has too, an overload
/// of a class helper, routines that stand on one line, and text outside ASCII before a declaration.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One index per fixture folder; every check reads one row of it or one finding.</summary>
  [TestFixture]
  [Category('v300r1')]
  TDLTV300r1NamesTest = class
  strict private
    FRec: TC4Rec;
    procedure CheckRows(AFx: TC4Fx; const ADb, ASql: string; const AWanted: TArray<string>);
    procedure CheckAlias(AFx: TC4Fx);
    procedure CheckHelper(AFx: TC4Fx);
    procedure CheckLine(AFx: TC4Fx);
    procedure CheckLint(AFx: TC4Fx);
    procedure CheckEncodings(AFx: TC4Fx);
    procedure CheckWideNames(AFx: TC4Fx);
    procedure CheckNearer(AFx: TC4Fx);
  public
    /// <summary>Indexes the fixtures and records all checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V300r1NamesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  FIXTURES  = 'tests\dltester\areas\v300r1\fixtures\';
  SHOWN_OUT = 900;   { characters of the tool output in a failure message }

  { check id = the row that must be there }
  CT_ALIAS: TArray<string> = [
    'alias-beside=run/Lab.pas TCustomLab > ExBase.TExPanel run/ExBase.pas',
    'alias-own-release=archive/two/Lab.pas TCustomLab > Comp.TPanelBase archive/two/Comp.pas',
    'alias-call=run/Lab.pas Paint > ExBase.TRoot.Paint'];
  CT_HELPER: TArray<string> = [
    'helper-string=11 System.SysUtils.TStringBuilder.Append',
    'helper-integer=12 System.SysUtils.TStringBuilder.Append',
    'helper-chain=13 System.SysUtils.TStringBuilder.Append',
    'helper-record=14 Hlp.TBuilderHelper.Append',
    'helper-self=16 System.SysUtils.TStringBuilder.Append'];
  { the project holds the unit of the library too: its helper is one helper, not two }
  CT_BOTH: TArray<string> = [
    'both-short=9 System.SysUtils.TStringHelper.Substring',
    'both-long=10 System.SysUtils.TStringHelper.Substring'];
  CT_LINE: TArray<string> = [
    'line-getter=GetX free',
    'line-setter=SetX effect',
    'line-function=F1 free',
    'line-shared-first=Loc1 unknown',
    'line-shared-second=Loc2 unknown',
    'line-many=Two effect'];
  { UseGrid.pas: a member of the ancestor in the library is nearer than a name of a used unit; the last two lines stand in
    a class without that ancestor }
  CT_LIBMEMBER: TArray<string> = [
    'libmember-write=20 ColCount Lib.Grid.TLibGrid.ColCount',
    'libmember-read=21 ColCount Lib.Grid.TLibGrid.ColCount',
    'libmember-enum=22 Loose Lib.Grid.TLibGrid.Loose',
    'libmember-call=23 Refresh Lib.Grid.TLibGrid.Refresh',
    'libmember-other-read=27 ColCount Vals.ColCount',
    'libmember-other-call=28 Refresh Vals.Refresh',
    'redeclared-type=32 Assign Lib.Grid.TLibFont.Assign'];
  { UseKinds.pas: a type the routine declares, and in the second routine the one of the used unit }
  CT_ROUTINE: TArray<string> = [
    'routine-type-pointer=16 PArr UseKinds.Run.PArr',
    'routine-type-array=17 TArr UseKinds.Run.TArr',
    'routine-type-record=18 TTri UseKinds.Run.TTri',
    'routine-field-pointer=21 Red UseKinds.Run.TTri.Red',
    'routine-field-array=22 Red UseKinds.Run.TTri.Red',
    'routine-field-record=23 Red UseKinds.Run.TTri.Red',
    'routine-outside-type=27 PArr Kinds.PArr',
    'routine-outside-field=30 Red Kinds.TTri.Red',
    'routine-type-handler=46 Same UseKinds.Same',
    'routine-type-handler-2=56 Same UseKinds.Same',
    'helper-of-builtin=66 Length System.@intrinsic.Length',
    'routine-type-cast=47 Blue UseKinds.Run3.TOwn.Blue'];
  { UseBoth.pas: two used units declare the name, a third one is in no index }
  CT_UNKNOWN: TArray<string> = ['unknown-unit=9 NoDate Two.NoDate'];
  { a value of the library, and the same name in a unit of the project that only the second file uses }
  CT_REACH: TArray<string> = [
    'reach-unused-unit=UseLib lkSecond Lib.Data.TLibKind.lkSecond',
    'reach-used-unit=UseFar lkSecond Far.TFarFlags.lkSecond'];
  { UseHelped.pas: a helper for an alias of a library type reaches the members of that type; the value of a scoped enum has no
    bare name; a private member of the `with` target is passed; the third class has a property of the helped name }
  CT_HELPED: TArray<string> = [
    'helped-alias=24 Blank Lib.Vals.TLibVal.Blank',
    'helped-member=28 Value Lib.Data.TLibGauge.Value',
    'helped-scoped=28 Blank Lib.Data.Blank',
    'helped-private=33 FValue UseHelped.TWork.FValue'];
  CT_TARGET: TArray<string> = ['helped-target=TLibGauge -'];
  { the values of a list written at a field stand beside the record or class, as dcc32 37.0 compiles them }
  CT_INLINE: TArray<string> = [
    'inline-enum=12 moTwo Modes.TRec.Mode.moTwo',
    'inline-set=13 opB Modes.TRec.Opts.opB',
    'inline-private=14 ckTwo Modes.TCls.FKind.ckTwo'];
  { UseData.pas: a read through a component of the form has a row when the component is a data field; the gauge is none }
  CT_FIELDS: TArray<string> = [
    'field-read=17 QueryNAME read',
    'field-write=19 QueryNAME write',
    'field-count=2 rows'];
  { a constructor of the library called without parentheses writes only what it makes }
  CT_MAKER: TArray<string> = ['maker-effect=MakeBag 1'];
  CT_LINT: TArray<string> = ['same-name-leak', 'case-field', 'case-parameter'];
  CT_ENCODINGS: TArray<string> = ['utf-8', 'utf-8-bom', 'ansi', 'utf-16'];
  CT_WIDE: TArray<string> = ['wide-reconcile', 'wide-chain', 'wide-receiver', 'wide-calls'];

  ENC_SOURCE = 'unit Enc;'#13#10'interface'#13#10'type'#13#10'  TItem = class'#13#10'  public'#13#10'    procedure Go;'#13#10'  end;'#13#10 +
    'procedure Run;'#13#10'implementation'#13#10'procedure TItem.Go;'#13#10'begin'#13#10'end;'#13#10'procedure Run;'#13#10'begin'#13#10 +
    '  { %s } var Z:= TItem.Create;'#13#10'  { %0:s } Z.Go;'#13#10'end;'#13#10'end.'#13#10;

function IdsOf(const ARows: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var Row: string in ARows do Result:= Result + [Row.Split(['='])[0]];
end;

{ Every row of AWanted must be a row of the answer. }
procedure TDLTV300r1NamesTest.CheckRows(AFx: TC4Fx; const ADb, ASql: string; const AWanted: TArray<string>);
begin
  var Answer: TC4Res:= AFx.Run(['sql', '--db', AFx.P(ADb), '--limit', '0', '--query', ASql]);
  for var Row: string in AWanted do
  begin
    var Id: string:= Row.Split(['='])[0];
    var Text: string:= Row.Substring(Length(Id) + 1);
    FRec.Add(Id, Answer.Out.Contains('[' + Text + ']'), 'wanted [' + Text + '] in ' + Copy(Answer.Out, 1, SHOWN_OUT));
  end;
end;

procedure TDLTV300r1NamesTest.CheckAlias(AFx: TC4Fx);
const
  SHORT_PATH = 'replace(substr(%s.path, instr(%0:s.path, ''alias'') + 6), char(92), ''/'')';
begin
  AFx.Run(['index', AFx.P('alias'), '--db', AFx.P('alias.sqlite'), '--deep']);
  CheckRows(AFx, 'alias.sqlite', 'SELECT ''['' || ' + Format(SHORT_PATH, ['f']) + ' || '' '' || s.name || '' > '' || t.qualified_name || '' '' || ' +
    Format(SHORT_PATH, ['g']) + ' || '']'' AS r FROM type_ancestors a JOIN symbols s ON s.id = a.symbol_id JOIN files f ON f.id = s.file_id ' +
    'JOIN symbols t ON t.id = a.ancestor_symbol_id JOIN files g ON g.id = t.file_id', Copy(CT_ALIAS, 0, 2));
  CheckRows(AFx, 'alias.sqlite', 'SELECT ''['' || ' + Format(SHORT_PATH, ['f']) + ' || '' '' || r.name_text || '' > '' || t.qualified_name || '']'' AS r ' +
    'FROM call_edges c JOIN refs r ON r.id = c.ref_id JOIN files f ON f.id = r.file_id JOIN symbols t ON t.id = c.target_symbol_id', Copy(CT_ALIAS, 2, 1));
  var Asked: TC4Res:= AFx.Run(['query', 'ancestors', '--name', 'TLab', '--db', AFx.P('alias.sqlite')]);
  FRec.Add('alias-query', Asked.Out.Contains('TPanelBase [class] -> TExPanel') and Asked.Out.Contains('TRoot'), Copy(Asked.Out, 1, SHOWN_OUT));
end;

procedure TDLTV300r1NamesTest.CheckHelper(AFx: TC4Fx);
begin
  AFx.Run(['index', AFx.P('rtl'), '--db', AFx.P('rtl.sqlite'), '--deep']);
  AFx.Run(['index', AFx.P('helper'), '--db', AFx.P('helper.sqlite'), '--deep', '--library-db', AFx.P('rtl.sqlite')]);
  CheckRows(AFx, 'helper.sqlite', 'SELECT ''['' || r.start_line || '' '' || COALESCE(t.qualified_name, r.external_target, ''-'') || '']'' AS r FROM refs r ' +
    'LEFT JOIN call_edges c ON c.ref_id = r.id LEFT JOIN symbols t ON t.id = c.target_symbol_id WHERE r.name_text = ''Append''', CT_HELPER);
  AFx.CopyFixture(FIXTURES + 'rtl', 'both');
  AFx.Run(['index', AFx.P('both'), '--db', AFx.P('both.sqlite'), '--deep', '--library-db', AFx.P('rtl.sqlite')]);
  CheckRows(AFx, 'both.sqlite', 'SELECT ''['' || r.start_line || '' '' || t.qualified_name || '']'' AS r FROM refs r JOIN call_edges c ON c.ref_id = r.id ' +
    'JOIN symbols t ON t.id = c.target_symbol_id WHERE r.name_text = ''Substring''', CT_BOTH);
end;

procedure TDLTV300r1NamesTest.CheckLine(AFx: TC4Fx);
begin
  AFx.Run(['index', AFx.P('line'), '--db', AFx.P('line.sqlite'), '--deep']);
  CheckRows(AFx, 'line.sqlite', 'SELECT ''['' || s.name || '' '' || CASE WHEN f.effect_free IS NULL THEN ''none'' WHEN f.effect_summary LIKE ''%?%'' ' +
    'THEN ''unknown'' WHEN f.effect_free = 1 THEN ''free'' ELSE ''effect'' END || '']'' AS r FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id', CT_LINE);
end;

procedure TDLTV300r1NamesTest.CheckNearer(AFx: TC4Fx);

  procedure CheckFolder(const AFolder: string; const AWanted: TArray<string>);
  begin
    AFx.Run(['index', AFx.P(AFolder), '--db', AFx.P(AFolder + '.sqlite'), '--deep', '--library-db', AFx.P('rtl.sqlite')]);
    CheckRows(AFx, AFolder + '.sqlite', 'SELECT ''['' || r.start_line || '' '' || r.name_text || '' '' || COALESCE(t.qualified_name, s.qualified_name, ' +
      'r.external_target, ''-'') || '']'' AS r FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN call_edges c ON c.ref_id = r.id LEFT JOIN symbols t ' +
      'ON t.id = c.target_symbol_id LEFT JOIN symbols s ON s.id = r.symbol_id WHERE f.path LIKE ''%Use%''', AWanted);
  end;

begin
  CheckFolder('libmember', CT_LIBMEMBER);
  CheckFolder('routine', CT_ROUTINE);
  CheckFolder('unknown', CT_UNKNOWN);
  CheckFolder('inline', CT_INLINE);
  CheckFolder('helped', CT_HELPED);
  CheckRows(AFx, 'helped.sqlite', 'SELECT ''['' || h.target_name || '' '' || COALESCE(s.kind, ''-'') || '']'' AS r FROM type_helpers h ' +
    'LEFT JOIN symbols s ON s.id = h.target_symbol_id', CT_TARGET);
  AFx.Run(['index', AFx.P('reach'), '--db', AFx.P('reach.sqlite'), '--deep', '--library-db', AFx.P('rtl.sqlite')]);
  CheckRows(AFx, 'reach.sqlite', 'SELECT ''['' || CASE WHEN f.path LIKE ''%UseLib%'' THEN ''UseLib '' ELSE ''UseFar '' END || r.name_text || '' '' || ' +
    'COALESCE(s.qualified_name, r.external_target, ''-'') || '']'' AS r FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE f.path LIKE ''%Use%''', CT_REACH);
  AFx.Run(['index', AFx.P('fields'), '--db', AFx.P('fields.sqlite'), '--deep', '--library-db', AFx.P('rtl.sqlite')]);
  CheckRows(AFx, 'fields.sqlite', 'SELECT ''['' || line || '' '' || field_text || '' '' || mode || '']'' AS r FROM ds_field_accesses UNION ALL ' +
    'SELECT ''['' || COUNT(*) || '' rows]'' FROM ds_field_accesses', CT_FIELDS);
  CheckRows(AFx, 'fields.sqlite', 'SELECT ''['' || s.name || '' '' || f.effect_free || '']'' AS r FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id',
    CT_MAKER);
end;

procedure TDLTV300r1NamesTest.CheckLint(AFx: TC4Fx);
begin
  AFx.Run(['index', AFx.P('same'), '--db', AFx.P('same.sqlite'), '--deep']);
  AFx.Run(['index', AFx.P('names'), '--db', AFx.P('names.sqlite'), '--deep']);
  var Same: TC4Res:= AFx.Run(['lint', AFx.P('same\User.pas'), '--db', AFx.P('same.sqlite')]);
  FRec.Add('same-name-leak', Same.Out.Contains('object-leak'), Copy(Same.Out, 1, SHOWN_OUT));
  var Names: TC4Res:= AFx.Run(['lint', AFx.P('names\Heirs.pas'), '--db', AFx.P('names.sqlite')]);
  FRec.Add('case-field', Names.Out.Contains('overwrite-before-read'), Copy(Names.Out, 1, SHOWN_OUT));
  FRec.Add('case-parameter', Names.Out.Contains('self-as-interface-in-constructor'), Copy(Names.Out, 1, SHOWN_OUT));
end;

{ The same unit in four encodings; the comment before the declaration has six Cyrillic letters. }
procedure TDLTV300r1NamesTest.CheckEncodings(AFx: TC4Fx);
const
  WORD_OUTSIDE_ASCII = #$044F#$0431#$043B#$043E#$043A#$043E;
  { 'name' of each encoding is its index in CT_ENCODINGS }
  WINDOWS_1251 = 1251;
begin
  var Source: string:= Format(ENC_SOURCE, [WORD_OUTSIDE_ASCII]);
  var Ansi: TEncoding:= TEncoding.GetEncoding(WINDOWS_1251);
  try
    var Bytes: TArray<TBytes>:= [TEncoding.UTF8.GetBytes(Source), TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(Source),
      Ansi.GetBytes(Source), TEncoding.Unicode.GetPreamble + TEncoding.Unicode.GetBytes(Source)];
    for var I: Integer:= 0 to High(CT_ENCODINGS) do
    begin
      var Name: string:= CT_ENCODINGS[I];
      TDirectory.CreateDirectory(AFx.P(Name));
      TFile.WriteAllBytes(AFx.P(Name + '\Enc.pas'), Bytes[I]);
      AFx.Run(['index', AFx.P(Name), '--db', AFx.P(Name + '.sqlite'), '--deep']);
      CheckRows(AFx, Name + '.sqlite', 'SELECT ''['' || r.name_text || '' > '' || t.qualified_name || '']'' AS r FROM call_edges c JOIN refs r ' +
        'ON r.id = c.ref_id JOIN symbols t ON t.id = c.target_symbol_id', [Name + '=Go > Enc.TItem.Go']);
    end;
  finally
    Ansi.Free;
  end;
end;

{ Names with letters outside ASCII, in an ANSI file and in a UTF-8 one: a project that uses a unit it does not list, and a
  routine reached through a member of such a name. }
procedure TDLTV300r1NamesTest.CheckWideNames(AFx: TC4Fx);
const
  NAME_LATIN = 'Gr'#$00F6#$00DF'e';
  NAME_CYRILLIC = #$041D#$0441#$0418#$0440#$044E;
  CP_ANSI = 1252;
  MISSING_SOURCE = 'unit %s; interface implementation end.';
  USER_SOURCE = 'unit Use;'#13#10'interface'#13#10'uses'#13#10'  %s;'#13#10'type'#13#10'  TNode = class'#13#10'    function %0:s: TNode;'#13#10 +
    '    procedure Go;'#13#10'  end;'#13#10'procedure Run(A: TNode);'#13#10'implementation'#13#10'function TNode.%0:s: TNode;'#13#10'begin'#13#10'  Result:= Self;'#13#10'end;'#13#10 +
    'procedure TNode.Go;'#13#10'begin'#13#10'end;'#13#10'procedure Run(A: TNode);'#13#10'begin'#13#10'  A.%0:s.Go;'#13#10'  Free%0:s(A);'#13#10'end;'#13#10'end.'#13#10;
  PROGRAM_SOURCE = 'program App;'#13#10'uses'#13#10'  Use in ''Use.pas'';'#13#10'begin'#13#10'end.'#13#10;
  PROJECT_SOURCE = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>App.dpr</MainSource></PropertyGroup>' +
    '<ItemGroup><DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile><DCCReference Include="Use.pas"/></ItemGroup></Project>';

  procedure WriteProject(const AFolder, AName: string; AEncoding: TEncoding);
  begin
    TDirectory.CreateDirectory(AFx.P(AFolder));
    TFile.WriteAllBytes(AFx.P(AFolder + '\Use.pas'), AEncoding.GetBytes(Format(USER_SOURCE, [AName])));
    TFile.WriteAllBytes(AFx.P(AFolder + '\' + AName + '.pas'), AEncoding.GetBytes(Format(MISSING_SOURCE, [AName])));
    TFile.WriteAllText(AFx.P(AFolder + '\App.dpr'), PROGRAM_SOURCE);
    TFile.WriteAllText(AFx.P(AFolder + '\App.dproj'), PROJECT_SOURCE);
    AFx.Run(['index', '--project', AFx.P(AFolder + '\App.dproj'), '--db', AFx.P(AFolder + '.sqlite'), '--deep']);
  end;

begin
  var Ansi: TEncoding:= TEncoding.GetEncoding(CP_ANSI);
  try
    WriteProject('wide-ansi', NAME_LATIN, Ansi);
    WriteProject('wide-utf8', NAME_CYRILLIC, TEncoding.UTF8);
  finally
    Ansi.Free;
  end;
  var Found: string:= AFx.Run(['reconcile-project', AFx.P('wide-ansi\App.dproj'), '--json']).Out;
  FRec.Add('wide-reconcile', Found.Contains('"usedBy": "Use"'), Copy(Found, 1, SHOWN_OUT));
  AFx.Run(['document', '--qname', 'Use.Run', '--db', AFx.P('wide-ansi.sqlite'), '--apply']);
  var Documented: string:= TFile.ReadAllText(AFx.P('wide-ansi\Use.pas'), TEncoding.ANSI);
  FRec.Add('wide-calls', Documented.Contains('Calls: Free' + NAME_LATIN + ', '), Copy(Documented, 1, SHOWN_OUT));
  const CALL_OF_GO = 'SELECT ''['' || t.qualified_name || '']'' AS r FROM call_edges c JOIN refs r ON r.id = c.ref_id JOIN symbols t ON t.id = c.target_symbol_id';
  CheckRows(AFx, 'wide-ansi.sqlite', CALL_OF_GO, ['wide-chain=Use.TNode.Go']);
  CheckRows(AFx, 'wide-utf8.sqlite', 'SELECT ''['' || hex(receiver_text) || '']'' AS r FROM refs WHERE name_text = ''Go'' AND receiver_text <> ''''',
    ['wide-receiver=412ED09DD181D098D180D18E']);
end;

procedure TDLTV300r1NamesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v300r1names');
  try
    for var Folder: string in ['alias', 'rtl', 'helper', 'both', 'line', 'same', 'names', 'libmember', 'routine', 'unknown', 'inline', 'helped', 'reach', 'fields'] do Fx.CopyFixture(FIXTURES + Folder, Folder);
    CheckAlias(Fx);
    CheckHelper(Fx);
    CheckNearer(Fx);
    CheckLine(Fx);
    CheckLint(Fx);
    CheckEncodings(Fx);
    CheckWideNames(Fx);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV300r1NamesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV300r1NamesTest.V300r1NamesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V300r1NamesCheck', IdsOf(CT_ALIAS) + ['alias-query'] + IdsOf(CT_HELPER) + IdsOf(CT_BOTH) + IdsOf(CT_LINE) +
    IdsOf(CT_LIBMEMBER) + IdsOf(CT_ROUTINE) + IdsOf(CT_UNKNOWN) + IdsOf(CT_INLINE) + IdsOf(CT_HELPED) + IdsOf(CT_TARGET) + IdsOf(CT_REACH) + IdsOf(CT_FIELDS) + IdsOf(CT_MAKER) + CT_LINT + CT_ENCODINGS + CT_WIDE);
  TDUnitX.RegisterTestFixture(TDLTV300r1NamesTest);

end.
