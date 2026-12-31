unit DLT.V313index.Includes;

/// <summary>2.13 INDEX313: names in the code of include files, which the index does not bind: safe-delete, change-signature, rename and
/// the repairs of the lint change every place or refuse and name the place.</summary>
/// <remarks>Category v313index. The project compiles, and the build without the left-out branches says nothing about a name that is
/// missing in them: only the refusal helps there.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One project whose units take in three include files; every check reads one answer of the engine.</summary>
  [TestFixture]
  [Category('v313index')]
  TDLTV313indexIncludesTest = class
  strict private
    FRec: TC4Rec;
    FFx : TC4Fx;
    procedure Index;
    function Ask(const AArgs: TArray<string>): string;
    procedure CheckRefused(const AId, ASaid, APlace: string);
    procedure CheckDelete;
    procedure CheckSignature;
    procedure CheckRename;
    procedure CheckRepairs;
    procedure CheckMoves;
  public
    /// <summary>Indexes the project and records all checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V313indexIncludesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils;

const
  FIXTURE   = 'tests\dltester\areas\v313index\fixtures\pp\';
  SHOWN_OUT = 6000;   { characters of the tool output in a failure message }
  UNIT_MAIN = 'takes\uMain.pas';
  UNIT_HELP = 'takes\uHelp.pas';

  CT_CHECKS: TArray<string> = [
    'delete-used-in-include', 'delete-used-in-left-out-branch-of-include', 'delete-used-in-left-out-include', 'delete-asked-in-left-out-include',
    'delete-control-unused',
    'signature-used-in-include', 'signature-used-in-left-out-branch-of-include', 'signature-used-in-left-out-include',
    'signature-control-writes-the-include', 'signature-include-is-proved',
    'rename-used-in-include', 'rename-used-in-left-out-include',
    'repair-dead-store-with-include', 'repair-control-dead-store', 'repair-name-used-in-left-out-include', 'repair-control-name',
    'move-used-in-left-out-branch', 'move-value-used-in-left-out-branch', 'move-body-with-left-out-branch', 'move-body-with-include',
    'move-control-routine', 'move-control-enum',
    'pull-up-body-with-left-out-branch', 'pull-up-private-used-in-left-out-branch', 'pull-up-control', 'pull-up-control-private',
    'superclass-body-with-left-out-branch', 'superclass-body-with-include', 'superclass-private-used-in-left-out-branch', 'superclass-control',
    'extract-in-routine-with-include', 'extract-control', 'retype-with-include', 'retype-control'];

procedure TDLTV313indexIncludesTest.Index;
begin
  FFx.Run(['index', '--project', FFx.P('takes\I.dproj'), '--db', FFx.P('takes.sqlite'), '--library-db', FFx.P('lib.sqlite')]);
end;

function TDLTV313indexIncludesTest.Ask(const AArgs: TArray<string>): string;
begin
  Result:= FFx.Run(AArgs + ['--apply', '--no-backup', '--db', FFx.P('takes.sqlite'), '--library-db', FFx.P('lib.sqlite'), '--project', FFx.P('takes\I.dproj')]).Out;
end;

{ Refused before anything is built, with the file and the line of the use. }
procedure TDLTV313indexIncludesTest.CheckRefused(const AId, ASaid, APlace: string);
begin
  FRec.Add(AId, ASaid.Contains(APlace) and not ASaid.Contains('compile gate: build 2'), 'wanted ' + APlace + ' in ' + Copy(ASaid, 1, SHOWN_OUT));
end;

procedure TDLTV313indexIncludesTest.CheckDelete;

  function Delete(const AName: string): string;
  begin
    Result:= Ask(['safe-delete', '--name', 'uHelp.' + AName]);
  end;

begin
  CheckRefused('delete-used-in-include', Delete('Spare'), 'body.inc:4');
  CheckRefused('delete-used-in-left-out-branch-of-include', Delete('Lost'), 'body.inc:7');
  CheckRefused('delete-used-in-left-out-include', Delete('Gone'), 'old.inc:1');
  CheckRefused('delete-asked-in-left-out-include', Delete('Asked'), 'old.inc:2');
  var Said: string:= Delete('Unused');
  FRec.Add('delete-control-unused', not FFx.Text(UNIT_HELP).Contains('Unused'), Copy(Said, 1, SHOWN_OUT));
  Index;
end;

procedure TDLTV313indexIncludesTest.CheckSignature;

  function Widen(const AName: string): string;
  begin
    Result:= Ask(['change-signature', '--name', 'uHelp.' + AName, '--add', 'AExtra: Integer=0']);
  end;

begin
  CheckRefused('signature-used-in-include', Widen('Say'), 'body.inc:3');
  CheckRefused('signature-used-in-left-out-branch-of-include', Widen('Lost'), 'body.inc:7');
  CheckRefused('signature-used-in-left-out-include', Widen('Gone'), 'old.inc:1');
  var Said: string:= Widen('Quiet');
  FRec.Add('signature-control-writes-the-include', FFx.Text('takes\methods.inc').Contains('Quiet(AMore, 0)'), Copy(Said, 1, SHOWN_OUT));
  { the unit and the include file }
  FRec.Add('signature-include-is-proved', Said.Contains('compiled every rewritten source file (2)') and not FFx.Text('takes\methods.inc').Contains('MESSAGE'),
    Copy(Said, 1, SHOWN_OUT));
  Index;
end;

procedure TDLTV313indexIncludesTest.CheckRename;

  function Renamed(const AName: string): string;
  begin
    Result:= Ask(['rename', '--kind', 'symbol', '--name', 'uHelp.' + AName, '--to', 'Fresh']);
  end;

begin
  CheckRefused('rename-used-in-include', Renamed('Say'), 'body.inc:3');
  CheckRefused('rename-used-in-left-out-include', Renamed('Gone'), 'old.inc:1');
end;

procedure TDLTV313indexIncludesTest.CheckRepairs;
begin
  var Said: string:= Ask(['lint', FFx.P(UNIT_MAIN), '--enable', 'overwrite-before-read', '--fix']);
  { body.inc reads Seen: no finding (2.16), so nothing to refuse. calm.inc does not name Loud: a finding, and the repair refuses. The routine without an
    include has the same store }
  FRec.Add('repair-dead-store-with-include', FFx.Text(UNIT_MAIN).Contains('Seen := 1;') and FFx.Text(UNIT_MAIN).Contains('Loud := 1;') and
    Said.Contains('takes in an include file at line'), Copy(Said, 1, SHOWN_OUT));
  FRec.Add('repair-control-dead-store', not FFx.Text(UNIT_MAIN).Contains('Twice := 1;'), Copy(Said, 1, SHOWN_OUT));
  Index;
  Said:= Ask(['lint', FFx.P(UNIT_MAIN), '--enable', 'field-name-prefix', '--fix', '--fix-naming']);
  FRec.Add('repair-name-used-in-left-out-include', not FFx.Text(UNIT_MAIN).Contains('FWorth'), Copy(Said, 1, SHOWN_OUT));
  FRec.Add('repair-control-name', FFx.Text(UNIT_MAIN).Contains('FPrice'), Copy(Said, 1, SHOWN_OUT));
end;

{ Plans only: a refusal names the place, a control has its edits. }
procedure TDLTV313indexIncludesTest.CheckMoves;

  function Plan(const AArgs: TArray<string>): string;
  begin
    Result:= FFx.Run(AArgs + ['--db', FFx.P('moves.sqlite')]).Out;
  end;

  procedure Refused(const AId, ASaid, APlace: string);
  begin
    FRec.Add(AId, ASaid.Contains('refused') and ASaid.Contains(APlace), 'wanted ' + APlace + ' in ' + Copy(ASaid, 1, SHOWN_OUT));
  end;

  procedure Planned(const AId, ASaid, AEdit: string);
  begin
    FRec.Add(AId, ASaid.Contains(AEdit) and not ASaid.Contains('refused'), 'wanted ' + AEdit + ' in ' + Copy(ASaid, 1, SHOWN_OUT));
  end;

  { A name with a dot is a member of a class and goes to the ancestor, any other to the other unit. }
  function Move(const AName: string): string;
  begin
    var Target: TArray<string>:= ['--to-unit', 'uTo'];
    if AName.Contains('.') then Target:= ['--to-class', 'uTo.TBase'];
    Result:= Plan(['move-member', '--plan', '--name', 'uFrom.' + AName] + Target);
  end;

  function Superclass(const AName: string): string;
  begin
    Result:= Plan(['extract-superclass', '--plan', '--class', 'uFrom.TWide', '--name', 'TWideBase', '--members', AName]);
  end;

  { The two lines from the first one that holds AText. }
  function Extract(const AText: string): string;
  const
    LINES_TAKEN = 2;
  begin
    var Text: string:= FFx.Text('moves\uFrom.pas');
    var First: Integer:= Text.Substring(0, Text.IndexOf(AText)).CountChar(#10) + 1;
    Result:= Plan(['extract-method', '--in', FFx.P('moves\uFrom.pas'), '--from-line', First.ToString, '--to-line', (First + LINES_TAKEN - 1).ToString, '--name', 'Part']);
  end;

begin
  FFx.Run(['index', '--project', FFx.P('moves\M.dproj'), '--db', FFx.P('moves.sqlite'), '--library-db', FFx.P('lib.sqlite')]);
  Refused('move-used-in-left-out-branch', Move('Called'), 'uUser.pas:10');
  Refused('move-value-used-in-left-out-branch', Move('TKind'), 'eOne at uUser.pas:11');
  Refused('move-body-with-left-out-branch', Move('Branched'), 'NEVERSET');
  Refused('move-body-with-include', Move('Included'), 'include file');
  Planned('move-control-routine', Move('Clean'), 'uUser.pas implementation +uTo');
  Planned('move-control-enum', Move('TPlain'), 'delete uFrom.pas');

  Refused('pull-up-body-with-left-out-branch', Move('TBox.Split'), 'left out of this build');
  Refused('pull-up-private-used-in-left-out-branch', Move('TBox.Secret'), 'Secret at uFrom.pas:');
  Planned('pull-up-control', Move('TBox.Whole'), 'pull-up');
  Planned('pull-up-control-private', Move('TBox.Open'), 'pull-up');

  Refused('superclass-body-with-left-out-branch', Superclass('Half'), 'left out of this build');
  Refused('superclass-body-with-include', Superclass('Taken'), 'include file');
  Refused('superclass-private-used-in-left-out-branch', Superclass('Own'), 'Own: uFrom.pas:');
  Planned('superclass-control', Superclass('Full'), 'pulled: Full');

  var Said: string:= Extract('Sum := ANumber');
  FRec.Add('extract-in-routine-with-include', Said.Contains('include file count.inc of the routine uses "Sum"') and not Said.Contains('insert after'), Copy(Said, 1, SHOWN_OUT));
  Planned('extract-control', Extract('Free := ANumber'), 'insert after');

  var Retype: TArray<string>:= ['extract-interface', '--plan', '--class', 'TThing', '--library-db', FFx.P('lib.sqlite'), '--retype-consumer'];
  Refused('retype-with-include', Plan(Retype + ['Mixed.AThing']), 'include file');
  Planned('retype-control', Plan(Retype + ['Plain.AThing']), 'TThing -> IThing');
end;

procedure TDLTV313indexIncludesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx := TC4Fx.Create('v313indexinc');
  try
    for var Folder: string in ['lib', 'takes', 'moves'] do FFx.CopyFixture(FIXTURE + Folder, Folder);
    FFx.Run(['index', FFx.P('lib'), '--db', FFx.P('lib.sqlite'), '--deep']);
    Index;
    CheckDelete;
    CheckSignature;
    CheckRename;
    CheckRepairs;
    CheckMoves;
  finally
    FreeAndNil(FFx);
  end;
end;

procedure TDLTV313indexIncludesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV313indexIncludesTest.V313indexIncludesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V313indexIncludesCheck', CT_CHECKS);
  TDUnitX.RegisterTestFixture(TDLTV313indexIncludesTest);

end.
