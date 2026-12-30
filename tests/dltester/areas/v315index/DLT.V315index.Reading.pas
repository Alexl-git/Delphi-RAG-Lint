unit DLT.V315index.Reading;

/// <summary>2.15 INDEX315: stop texts in the head of a unit, units without a symbol, files for .NET, include files, list lines of a form,
/// and the counts of the summary line.</summary>
/// <remarks>Category v315index.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One folder index with a file per case; every check reads one row of it or one line of the output.</summary>
  [TestFixture]
  [Category('v315index')]
  TDLTV315indexReadingTest = class
  strict private
    FRec: TC4Rec;
    procedure CheckRows(const ARows: TArray<string>; const AAnswer: string);
    procedure WriteHeads(AFx: TC4Fx);
    procedure WriteOthers(AFx: TC4Fx);
    procedure CheckFolder(AFx: TC4Fx);
    procedure CheckLibrary(AFx: TC4Fx);
    procedure CheckForm(AFx: TC4Fx);
  public
    /// <summary>Writes and indexes the files and records all checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V315indexReadingCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils;

const
  SHOWN_OUT = 6000;  { characters of the tool output in a failure message }
  ABSENT    = '!';   { before a text that must not be there }

  { unit and routine of the rows of the index }
  CT_SYMBOLS: TArray<string> = [
    'stop-text-before-interface=Before.Foo:9',
    'stop-text-with-quotes=Quoted.Foo:10',
    'stop-text-behind-interface=Behind.Foo:10',
    'stop-text-in-the-other-branch=Other.Foo:9',
    'stop-text-off-changes-nothing=Off.Foo:7',
    'interface-in-a-branch-stays=Branch.Foo:7',
    'stop-text-in-a-library=Driver.Foo:7',
    'text-outside-a-condition-is-no-unit=!Plain.Foo',
    'net-attribute-and-namespace-has-no-symbol=!Net.TNet',
    'net-two-units-has-no-symbol=!Net2.TNet2',
    'net-one-sign-is-read=OneSign.Foo',
    'net-under-clr-is-read=Clr.Foo',
    'net-own-unit-names-are-read=OwnNames.Foo'];

  CT_OUTPUT: TArray<string> = [
    'summary-parse-errors=parse-errors=3,',
    'summary-non-unit=skipped-non-unit=2,',
    'summary-other-platform=other-platform=3',
    'summary-include-parts=include-parts=2',
    'summary-no-symbols=no-symbols=2',
    'empty-unit-is-named=nothing could be read from them:',
    'empty-unit-path=Mute.pas: ',
    'include-of-a-unit-says-part=part of 1 unit(s)',
    'include-of-nobody-says-fragment=not used by any unit',
    'real-error-stays-an-error=Wrong.pas(',
    'include-of-a-wrong-unit-stays-an-error=bad.inc('];

  CT_LIBRARY: TArray<string> = [
    'library-errors-are-apart', 'library-errors-old-field', 'clean-library-has-no-new-field', 'missing-unit-is-not-found', 'muted-unit-is-found',
    'query-names-the-muted-unit', 'query-unknown-unit-has-no-note', 'clr-build-reads-net-files'];

  { item text of the list of F.dfm, with <TAB> for #9 }
  CT_FORM: TArray<string> = [
    'list-line-with-tab=CODE<TAB>10<TAB>Code',
    'list-line-with-accent=caf' + '<E9>',
    'list-next-line-is-its-own=[PLAIN]',
    'list-count=[count 4]'];

function IdsOf(const ARows: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var Row: string in ARows do Result:= Result + [Row.Split(['='])[0]];
end;

function Lines(const ALines: TArray<string>): string;
begin
  Result:= string.Join(#10, ALines) + #10;
end;

{ The rest of a unit that has one routine. }
function Tail: string;
begin
  Result:= Lines(['procedure Foo;', 'implementation', 'procedure Foo;', 'begin', 'end;', 'end.']);
end;

{ The lines of an index run that say what was read and what was not. }
function Telling(const AText: string): string;
begin
  Result:= '';
  for var Line: string in AText.Split([#10]) do
    if Line.Contains('->') or Line.Contains('DIAG') or Line.Contains('INCLUDE') or Line.Contains('NONUNIT') or Line.Contains('PLATFORM') or Line.StartsWith('Done') then
      Result:= Result + Line.Trim + ' / ';
end;

{ ARows: id=what must stand in AAnswer; ABSENT before it = must not stand there. }
procedure TDLTV315indexReadingTest.CheckRows(const ARows: TArray<string>; const AAnswer: string);
begin
  for var Row: string in ARows do
  begin
    var Wanted: string:= Row.Substring(Row.IndexOf('=') + 1);
    var Absent: Boolean:= Wanted.StartsWith(ABSENT);
    var Found: Boolean:= if Absent then AAnswer.Contains(Wanted.Substring(1)) else AAnswer.Contains(Wanted);
    { an empty answer is no answer: "not there" would hold for it }
    FRec.Add(Row.Split(['='])[0], (Found <> Absent) and AAnswer.Contains('['), 'wanted ' + Wanted + ' in ' + Copy(AAnswer, 1, SHOWN_OUT));
  end;
end;

{ A library stops its compiler with plain text under a condition that a normal build sets off. }
procedure TDLTV315indexReadingTest.WriteHeads(AFx: TC4Fx);
begin
  AFx.Put('src\Before.pas', Lines(['unit Before;', '', '{$IFNDEF MYLIB}', '  !!! Define MYLIB in your project !!!', '{$ENDIF}', '', 'interface', '']) + Tail);
  AFx.Put('src\Quoted.pas', Lines(['unit Quoted;', '{$IFNDEF MYLIB}', '  {$IFDEF NOPE}', '  xx', '  {$ELSE}', '  ! only with "MYLIB" (it can''t be built) ;', '  {$ENDIF}', '{$ENDIF}', 'interface']) + Tail);
  AFx.Put('src\Behind.pas', Lines(['unit Behind;', '', 'interface', '', '{$IFNDEF MYLIB}', '  !!! Define MYLIB in your project !!!', '{$ENDIF}', '', '']) + Tail);
  AFx.Put('src\Other.pas', Lines(['unit Other;', '{$IFDEF MYLIB}', '{$ELSE}', 'STOP: MYLIB is not set', '{$ENDIF}', '', 'interface', '']) + Tail);
  AFx.Put('src\Off.pas', Lines(['unit Off;', '{$IFDEF MYLIB}', '  !!! not with MYLIB !!!', '{$ENDIF}', 'interface', '']) + Tail);
  AFx.Put('src\Branch.pas', Lines(['unit Branch;', '{$IFDEF MSWINDOWS}', 'interface', '{$ELSE}', 'interface', '{$ENDIF}']) + Tail);
  AFx.Put('src\Driver.dpr', Lines(['library Driver;', '', '{$IFNDEF PRNDRV}', '  !! Define PRNDRV in Project | Options', '{$ENDIF}', '', 'procedure Foo;', 'begin', 'end;', '', 'begin', 'end.']));
  AFx.Put('src\Plain.pas', Lines(['unit Plain;', 'WARNINGHEADER', 'interface']) + Tail);
end;

procedure TDLTV315indexReadingTest.WriteOthers(AFx: TC4Fx);
begin
  AFx.Put('src\Net.pas', Lines(['unit Net;', 'interface', 'uses', '  System.Drawing;', 'type', '  TNet = class', '  end;', 'implementation',
    '[assembly: AssemblyTitle(''x'')]', '[assembly: AssemblyVersion(''1.0'')]', 'end.']));
  AFx.Put('src\Net2.pas', Lines(['unit Net2;', 'interface', 'uses', '  System.Drawing, System.Collections.Specialized;', 'type', '  TNet2 = class', '  end;', 'implementation', 'end.']));
  AFx.Put('src\NetPack.dpk', Lines(['package NetPack;', 'requires', '  Borland.Delphi,', '  Borland.Vcl;', '[assembly: AssemblyTitle(''x'')]', 'end.']));
  AFx.Put('src\OneSign.pas', Lines(['unit OneSign;', 'interface', 'uses', '  System.Drawing;']) + Tail);
  AFx.Put('src\Clr.pas', Lines(['unit Clr;', 'interface', '{$IFDEF CLR}', 'uses System.Drawing, System.Collections.Specialized;', '{$ENDIF}']) + Tail);
  AFx.Put('src\OwnNames.pas', Lines(['unit OwnNames;', 'interface', 'uses', '  System.SysUtils, System.Classes, System.Generics.Collections, System.Types;']) + Tail);

  AFx.Put('src\Mute.pas', Lines(['unit Mute;', 'just some words']));
  AFx.Put('src\Wrong.pas', Lines(['unit Wrong;', 'interface', 'implementation', 'procedure Bad;', 'begin', '  x := := 3;', 'end;', 'end.']));
  AFx.Put('src\Host.pas', Lines(['unit Host;', 'interface', 'procedure P;', 'implementation', 'procedure P;', 'asm', '{$I part.inc}', 'end;', 'end.']));
  AFx.Put('src\part.inc', Lines(['  mov eax, 1', '  db 3, 4']));
  AFx.Put('src\lone.inc', Lines(['  mov eax, 1', '  db 3, 4']));
  AFx.Put('src\BadHost.pas', Lines(['unit BadHost;', 'interface', 'implementation', 'procedure Q;', 'asm', '{$I bad.inc}', 'end;', 'procedure R;', 'begin', '  x := := 3;', 'end;', 'end.']));
  AFx.Put('src\bad.inc', Lines(['  mov eax, 1', '  db 3, 4']));
end;

procedure TDLTV315indexReadingTest.CheckFolder(AFx: TC4Fx);
begin
  WriteHeads(AFx);
  WriteOthers(AFx);
  var Said: string:= AFx.Run(['index', AFx.P('src'), '--db', AFx.P('src.sqlite'), '--library-db', 'none']).Out;
  CheckRows(CT_SYMBOLS, AFx.Run(['sql', '--db', AFx.P('src.sqlite'), '--limit', '0', '--query', 'SELECT ''['' || qualified_name || '':'' || start_line || '']'' AS r FROM symbols']).Out);
  CheckRows(CT_OUTPUT, '[' + Telling(Said) + Said);

  { the same file under --define CLR is a file of this build }
  AFx.Run(['index', AFx.P('src'), '--db', AFx.P('clr.sqlite'), '--library-db', 'none', '--define', 'CLR']);
  var Net: string:= AFx.Run(['query', '--name', 'TNet2', '--exact', '--db', AFx.P('clr.sqlite')]).Out;
  FRec.Add('clr-build-reads-net-files', Net.Contains('1 match(es)'), Net);
end;

procedure TDLTV315indexReadingTest.CheckLibrary(AFx: TC4Fx);
begin
  AFx.Put('lib\LibMute.pas', Lines(['unit LibMute;', 'just some words']));
  AFx.Put('lib\LibWrong.pas', AFx.Text('src\Wrong.pas').Replace('Wrong', 'LibWrong'));
  var Said: string:= AFx.Run(['index', AFx.P('lib'), '--db', AFx.P('library-t.sqlite'), '--library-db', 'none']).Out;
  FRec.Add('library-errors-are-apart', Said.Contains('errors-in-library=1'), Copy(Said, 1, SHOWN_OUT));
  FRec.Add('library-errors-old-field', Said.Contains('parse-errors=1,'), Telling(Said));

  AFx.Put('fine\Fine.pas', Lines(['unit Fine;', 'interface']) + Tail);
  Said:= AFx.Run(['index', AFx.P('fine'), '--db', AFx.P('library-f.sqlite'), '--library-db', 'none']).Out;
  FRec.Add('clean-library-has-no-new-field', Said.Contains('parse-errors=0') and not Said.Contains('errors-in-library') and not Said.Contains('no-symbols'), Telling(Said));

  AFx.Put('app\App.dpr', Lines(['program App;', 'uses', '  LibMute in ''LibMute.pas'',', '  Gone in ''Gone.pas'';', 'begin', 'end.']));
  Said:= AFx.Run(['index', '--project', AFx.P('app\App.dpr'), '--db', AFx.P('app.sqlite'), '--library-db', AFx.P('library-t.sqlite')]).Out;
  FRec.Add('missing-unit-is-not-found', Said.Contains('unit Gone: ') and not Said.Contains('unit Gone: found'), Copy(Said, 1, SHOWN_OUT));
  FRec.Add('muted-unit-is-found', Said.Contains('unit LibMute: found in the library, but nothing could be read from it'), Copy(Said, 1, SHOWN_OUT));

  Said:= AFx.Run(['query', '--name', 'LibMute', '--exact', '--db', AFx.P('library-t.sqlite')]).Out;
  FRec.Add('query-names-the-muted-unit', Said.Contains('0 match(es)') and Said.Contains('the file of unit LibMute was found, but nothing could be read from it'), Said);
  Said:= AFx.Run(['query', '--name', 'Mute', '--exact', '--db', AFx.P('library-t.sqlite')]).Out;
  FRec.Add('query-unknown-unit-has-no-note', Said.Contains('0 match(es)') and not Said.Contains('was found'), Said);
end;

procedure TDLTV315indexReadingTest.CheckForm(AFx: TC4Fx);
begin
  AFx.Put('form\F.pas', Lines(['unit F;', 'interface', 'type', '  TF = class(TForm)', '  end;', 'implementation', '{$R *.dfm}', 'end.']));
  AFx.Put('form\F.dfm', Lines(['object F: TF', '  object G: TListBox', '    Items.Strings = (', '      ''CODE''#9''10''#9''Code''', '      ''PLAIN''', '      ''caf''#233', '      ''last'')', '  end', 'end']));
  AFx.Run(['index', AFx.P('form'), '--db', AFx.P('form.sqlite'), '--library-db', 'none']);
  CheckRows(CT_FORM, AFx.Run(['sql', '--db', AFx.P('form.sqlite'), '--query', 'SELECT ''['' || replace(replace(value_text, char(9), ''<TAB>''), char(233), ''<E9>'') || '']'' AS r ' +
    'FROM dfm_properties WHERE value_kind = ''string'' UNION ALL SELECT ''[count '' || count(*) || '']'' FROM dfm_properties WHERE value_kind = ''string''']).Out);
end;

procedure TDLTV315indexReadingTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v315indexread');
  try
    CheckFolder(Fx);
    CheckLibrary(Fx);
    CheckForm(Fx);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV315indexReadingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV315indexReadingTest.V315indexReadingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V315indexReadingCheck', IdsOf(CT_SYMBOLS) + IdsOf(CT_OUTPUT) + CT_LIBRARY + IdsOf(CT_FORM));
  TDUnitX.RegisterTestFixture(TDLTV315indexReadingTest);

end.
