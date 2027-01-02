unit DLT.V320trans.Branches;

/// <summary>2.20 TRANS320: a text in a branch this build does not compile ({$IFDEF}) is in the table of export-texts, marked; its translation is
/// not gone.</summary>
/// <remarks>Spec: docs\wiki\export-texts.md. Category v320trans.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Texts of other builds.</summary>
  [TestFixture]
  [Category('v320trans')]
  TDLV320BranchesTest = class
  strict private
    FWork: string;
    function P(const pName: string): string;
    function Rows(const pBody: string): string;
  public
    /// <summary>A new folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The branch this build compiles is as before, the others are marked and come behind it.</summary>
    [Test] procedure Marked;
    /// <summary>ELSE, ELSEIF, a block in a block, and two blocks with one condition that only make sense together.</summary>
    [Test] procedure ManyBranches;
    /// <summary>A directive in a text, in a comment and one that is never closed do not confuse it.</summary>
    [Test] procedure NoDirective;
    /// <summary>A password of another build is masked.</summary>
    [Test] procedure Password;
    /// <summary>check-texts does not call a translation gone because of the build.</summary>
    [Test] procedure NotGone;
    /// <summary>The versions of a unit have its length and its line ends.</summary>
    [Test] procedure Versions;
  end;

implementation

uses
  System.IOUtils, System.SysUtils, DLT.Engine, DLT.WorkDir, DRagLint.Report.TextsBranches, DRagLint.Report.TextsTable;

function TDLV320BranchesTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLV320BranchesTest.Setup;
begin
  FWork:= TDLWorkDir.New('v320branch');
end;

procedure TDLV320BranchesTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ `text;text (reason);` of a program whose only unit has pBody in a routine from line 6 on. }
function TDLV320BranchesTest.Rows(const pBody: string): string;
begin
  TDLWorkDir.WriteAsciiCrlf(P('App.dpr'), 'program App;'#10'uses'#10'  uA in ''uA.pas'';'#10'begin'#10'end.'#10);
  TDLWorkDir.WriteAsciiCrlf(P('uA.pas'), 'unit uA;'#10'interface'#10'implementation'#10'procedure Go;'#10'begin'#10 + pBody + 'end;'#10'end.'#10);
  var Answer: TDLRunResult:= TDLEngine.Run(['export-texts', '--project', P('App.dpr'), '--output', P('texts.csv')], FWork);
  Assert.AreEqual(0, Answer.ExitCode, Answer.StdErr);
  Result:= '';
  var Lines: TArray<string>:= TFile.ReadAllLines(P('texts.csv'));
  for var I: Integer:= 1 to High(Lines) do
  begin
    var Cells: TArray<string>:= Lines[I].Split([',']);
    if Cells[2] <> 'uA.pas' then { the program names its unit }
      Result:= Result + Cells[2] + (if Cells[3] = '' then '' else ' (' + Cells[3] + ')') + ';';
  end;
end;

procedure TDLV320BranchesTest.Marked;
begin
  Assert.AreEqual('Order was sent;Done;Order was tested (not in this build);', Rows('{$IFDEF NEVER_SET}'#10'  ShowMessage(''Order was tested'');'#10'{$ELSE}'#10 +
    '  ShowMessage(''Order was sent'');'#10'{$ENDIF}'#10'  ShowMessage(''Done'');'#10));
  Assert.AreEqual('Order was sent;Done;', Rows('{$IFNDEF NEVER_SET}'#10'  ShowMessage(''Order was sent'');'#10'{$ENDIF}'#10'  ShowMessage(''Done'');'#10), 'control');
end;

procedure TDLV320BranchesTest.ManyBranches;
begin
  Assert.AreEqual('Third one;First one (not in this build);Second one (not in this build);', Rows('{$IF Defined(NEVER_A)}'#10'  ShowMessage(''First one'');'#10 +
    '{$ELSEIF Defined(NEVER_B)}'#10'  ShowMessage(''Second one'');'#10'{$ELSE}'#10'  ShowMessage(''Third one'');'#10'{$ENDIF}'#10));
  Assert.AreEqual('Inner one (not in this build);Inner two (not in this build);Outer one (not in this build);', Rows('{$IFDEF NEVER_A}'#10'  {$IFDEF NEVER_B}'#10 +
    '  ShowMessage(''Inner one'');'#10'  {$ELSE}'#10'  ShowMessage(''Inner two'');'#10'  {$ENDIF}'#10'  ShowMessage(''Outer one'');'#10'{$ENDIF}'#10), 'a block in a block');
  Assert.AreEqual('The end;If it is so (not in this build);', Rows('{$IFDEF NEVER_A}'#10'  if Ok then'#10'  begin'#10'{$ENDIF}'#10'  ShowMessage(''The end'');'#10 +
    '{$IFDEF NEVER_A}'#10'    ShowMessage(''If it is so'');'#10'  end;'#10'{$ENDIF}'#10), 'begin in one, end in the other');
end;

procedure TDLV320BranchesTest.NoDirective;
begin
  Assert.AreEqual('Write {$IFDEF X} here;Done;Tested now (not in this build);', Rows('  ShowMessage(''Write {$IFDEF X} here'');'#10'  // {$IFDEF Y}'#10'{$IFDEF NEVER_A}'#10 +
    '  ShowMessage(''Tested now'');'#10'{$ENDIF}'#10'  ShowMessage(''Done'');'#10));
end;

procedure TDLV320BranchesTest.Password;
begin
  Assert.AreEqual('Done;<masked> (password or connection);', Rows('{$IFDEF NEVER_A}'#10'  Conn.Password := ''herbstwind'';'#10'{$ENDIF}'#10'  ShowMessage(''Done'');'#10));
end;

procedure TDLV320BranchesTest.NotGone;
begin
  Rows('  ShowMessage(''Order was sent'');'#10'  ShowMessage(''Done'');'#10);
  var Table: string:= TFile.ReadAllText(P('texts.csv'));
  TDLEngine.Run(['export-texts', '--project', P('App.dpr'), '--language', 'de', '--output', P('de.csv')], FWork);
  Table:= TFile.ReadAllText(P('de.csv'));
  Assert.Contains(Table, 'translation_de');
  var Lines: TArray<string>:= TFile.ReadAllLines(P('de.csv'));
  var Column: Integer:= 0;
  while Lines[0].Split([','])[Column] <> 'translation_de' do
    Inc(Column);
  for var I: Integer:= 1 to High(Lines) do
  begin
    var Cells: TArray<string>:= Lines[I].Split([',']);
    Cells[Column]:= 'Neu ' + Cells[2];
    Lines[I]:= string.Join(',', Cells);
  end;
  TFile.WriteAllLines(P('de.csv'), Lines, TEncoding.UTF8);
  var Taken: TDLRunResult:= TDLEngine.Run(['import-texts', '--from', P('de.csv'), '--project', P('App.dpr'), '--language', 'de', '--apply'], FWork);
  Assert.AreEqual(0, Taken.ExitCode, Taken.StdOut + Taken.StdErr);
  Rows('{$IFDEF NEVER_A}'#10'  ShowMessage(''Order was sent'');'#10'{$ENDIF}'#10'  ShowMessage(''Done'');'#10);
  var Check: TDLRunResult:= TDLEngine.Run(['check-texts', '--project', P('App.dpr'), '--language', 'de'], FWork);
  Assert.Contains(Check.StdOut, '3 valid');
  Assert.Contains(Check.StdOut, '0 gone');
  Rows('  ShowMessage(''Done'');'#10);
  Assert.Contains(TDLEngine.Run(['check-texts', '--project', P('App.dpr'), '--language', 'de'], FWork).StdOut, '1 gone', 'control: the text is deleted');
end;

procedure TDLV320BranchesTest.Versions;
const
  SAMPLE = 'a {$IFDEF X}''b'''#13#10'{$ELSE} ''c'' {$ENDIF} d';
begin
  var Raw: TBytes:= TEncoding.ASCII.GetBytes(SAMPLE);
  var Read: TBytes:= TEncoding.ASCII.GetBytes('a              '#13#10'        ''c''          d');
  Assert.AreEqual<Integer>(Length(Raw), Length(Read), 'the sample');
  var Found: TArray<TBytes>:= OtherBranches(Raw, Read);
  Assert.AreEqual<Integer>(1, Length(Found));
  Assert.AreEqual('a           ''b'''#13#10'                     d', TEncoding.ASCII.GetString(Found[0]));
  Assert.AreEqual<Integer>(0, Length(OtherBranches(Raw, Raw)), 'nothing is left out');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV320BranchesTest);
end.
