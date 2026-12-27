unit DLT.V300r1.Edits;

/// <summary>2.10 R1: an index that followed a chain of random edits holds the same rows as an index made afresh from the edited sources.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Two chains of edits over generated units, one without a library index and one with it. The random numbers have a fixed seed.</summary>
  [TestFixture]
  [Category('v300r1')]
  TDLTV300r1EditsTest = class
  strict private
    FRec: TC4Rec;
    procedure CheckTwice(AFx: TC4Fx);
    procedure RunChain(AFx: TC4Fx; const AName, ALibrary: string; ASeed: Integer);
  public
    /// <summary>Runs both chains and records one check per round.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V300r1EditsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T4fs16.H2Common;

const
  UNIT_COUNT  = 40;  { enough that a few edits do not make the engine resolve the whole index }
  ROUNDS      = 8;
  EDITS       = 3;   { per round }
  SHARED_FILE = 'shared.inc';
  CHAIN_PLAIN = 'plain';
  CHAIN_LIB   = 'library';
  TWICE       = 'twice';
  SEED_PLAIN  = 11;
  SEED_LIB    = 23;

type
  TEdit = (edDelete, edRenameType, edRenameMember, edRetype, edDropUses, edDropRoutine, edDropField, edInclude);

  { One generated unit; an edit turns one switch over, so a second edit of the same kind takes the first one back. }
  TUnitModel = record
    Parent, Peer: Integer; { the units of its ancestor and of its field; -1 for the first ones }
    Off: set of TEdit;
  end;

  TCorpus = record
  strict private
    FFolder : string;
    FRoot   : string; { the ancestor of the first classes }
    FRootUse: string;
    FNext   : Cardinal;
    FUnits  : TArray<TUnitModel>;
    FInclude: Boolean;
    function Random(ABelow: Integer): Integer;
    function UnitText(AIndex: Integer): string;
    procedure Write(AIndex: Integer);
    procedure WriteInclude;
  public
    procedure Make(const AFolder, ARoot, ARootUse: string; ASeed: Integer);
    function Edit(ASmall: Boolean): string;
  end;

{ A generator of our own: the sequence of the RTL may change with a release. }
function TCorpus.Random(ABelow: Integer): Integer;
const
  FACTOR = 1_103_515_245;
  STEP   = 12345;
  SHIFT  = 16;
begin
  FNext := Cardinal((UInt64(FNext) * FACTOR + STEP) and High(Cardinal));
  Result:= Integer((FNext shr SHIFT) mod Cardinal(ABelow));
end;

{ Every unit has names of its own and names all units have (Shared, Level, Common, kCommon). The other units keep the
  names a unit had at first, so a rename breaks their references. TMark: Weigh runs the class operator without a ref that
  names it, the operator calls Weigh and a routine of another unit. }
function TCorpus.UnitText(AIndex: Integer): string;
begin
  var U     : TUnitModel:= FUnits[AIndex];
  var Id    : string := Format('%.2d', [AIndex]);
  var OwnTag: string := if edRenameType in U.Off then 'Rx' else '';
  var Take  : string := if edRenameMember in U.Off then 'TakeRx' else 'Take';
  var Value : string := if edRetype in U.Off then 'string' else 'Integer';
  var Item  : string := 'TItem' + Id + OwnTag;
  var Parent: string := if U.Parent >= 0 then Format('TItem%.2d', [U.Parent]) else FRoot;
  var Peer  : string := if U.Peer >= 0 then Format('TItem%.2d', [U.Peer]) else Item;
  var PeerField: string:= Format('Peer%.2d', [if U.Peer >= 0 then U.Peer else AIndex]);
  var Rate  : string := 'Rate' + Id + (if edRenameMember in U.Off then 'Rx' else '');
  var PeerRate: string:= if U.Peer >= 0 then Format('Rate%.2d', [U.Peer]) else Rate;
  var Used  : TArray<string>:= [];
  if U.Parent >= 0 then Used:= Used + [Format('U%.2d', [U.Parent])] else if FRootUse <> '' then Used:= Used + [FRootUse];
  if (U.Peer >= 0) and (U.Peer <> U.Parent) and (edDropUses not in U.Off) then Used:= Used + [Format('U%.2d', [U.Peer])];
  var L: TArray<string>:= ['unit U' + Id + ';', 'interface'];
  if Length(Used) > 0 then L:= L + ['uses', '  ' + string.Join(', ', Used) + ';'];
  L:= L + ['type', '  TKind' + Id + ' = (kOne' + Id + ', kCommon);', '  ' + Item + ' = class(' + Parent + ')', '  private'];
  if (edDropField not in U.Off) then L:= L + ['    FPeer: ' + Peer + ';'];
  L:= L + ['    FValue: ' + Value + ';', '  public'];
  if (edDropField not in U.Off) then L:= L + ['    property Peer' + Id + ': ' + Peer + ' read FPeer write FPeer;'];
  L:= L + [if U.Parent >= 0 then '    property Value;' else '    property Value: ' + Value + ' read FValue write FValue;'];
  L:= L + ['    function ' + Take + '(A: Integer): Integer; overload;', '    function ' + Take + '(const A: string): Integer; overload;'];
  if (edDropRoutine not in U.Off) then L:= L + ['    procedure Shared;'];
  L:= L + ['  end;', 'const', '  Level = ' + IntToStr(AIndex) + ';'];
  if (edDropRoutine not in U.Off) then L:= L + ['procedure Common;'];
  L:= L + ['type', '  TMark' + Id + ' = record', '    V: Integer;', '    class operator Implicit(const A: TMark' + Id + '): Integer;', '  end;',
    'function ' + Rate + ': Integer;', 'procedure Run' + Id + '(A: ' + Item + '; B: ' + Peer + ');', 'implementation', '{$I ' + SHARED_FILE + '}'];
  L:= L + ['var', '  GRate: Integer;', 'function ' + Rate + ': Integer;', 'begin', '  Inc(GRate);', '  Result:= GRate;', 'end;',
    'function Weigh(const A: TMark' + Id + '): Integer;', 'begin', '  if A.V > 0 then Result:= A else Result:= 0;', 'end;',
    'class operator TMark' + Id + '.Implicit(const A: TMark' + Id + '): Integer;', 'begin', '  Result:= Weigh(A) + ' + PeerRate + ';', 'end;'];
  L:= L + ['function ' + Item + '.' + Take + '(A: Integer): Integer;', 'begin', '  Result:= A + Level;', 'end;'];
  L:= L + ['function ' + Item + '.' + Take + '(const A: string): Integer;', 'begin', '  Result:= Length(A);', 'end;'];
  if (edDropRoutine not in U.Off) then
    L:= L + ['procedure ' + Item + '.Shared;', 'begin', '  FValue:= Value;', '  Take(Level);', 'end;', 'procedure Common;', 'begin', '  IncludedCall;', 'end;'];
  L:= L + ['procedure Run' + Id + '(A: ' + Item + '; B: ' + Peer + ');', 'begin', '  A.Shared;', '  B.Take(Level);', '  B.Take(''x'');',
    '  A.Peer' + Id + '.Take(Ord(kCommon));', '  A.Peer' + Id + '.' + PeerField + '.Shared;', '  B.Value:= A.Value;', '  if IncludedValue > Level then', '    Common;',
    '  with B do', '    Shared;', '  ' + Parent + '(A).Free;', 'end;', 'end.'];
  Result:= string.Join(#13#10, L) + #13#10;
end;

procedure TCorpus.Write(AIndex: Integer);
begin
  var Path: string:= TPath.Combine(FFolder, Format('U%.2d.pas', [AIndex]));
  if edDelete in FUnits[AIndex].Off then TFile.Delete(Path)
  else TFile.WriteAllText(Path, UnitText(AIndex), TEncoding.ASCII);
end;

procedure TCorpus.WriteInclude;
begin
  TFile.WriteAllText(TPath.Combine(FFolder, SHARED_FILE), 'const'#13#10'  IncludedValue = 5;'#13#10'procedure IncludedCall;'#13#10'begin'#13#10 +
    (if FInclude then '  Common;'#13#10 else '') + 'end;'#13#10, TEncoding.ASCII);
end;

procedure TCorpus.Make(const AFolder, ARoot, ARootUse: string; ASeed: Integer);
const
  ROOTS = 4; { classes without an ancestor in the corpus }
begin
  FFolder := AFolder;
  FRoot   := ARoot;
  FRootUse:= ARootUse;
  FNext   := ASeed;
  FInclude:= False;
  TDirectory.CreateDirectory(FFolder);
  SetLength(FUnits, UNIT_COUNT);
  WriteInclude;
  for var I: Integer:= 0 to High(FUnits) do
  begin
    FUnits[I].Off   := [];
    FUnits[I].Parent:= if I < ROOTS then -1 else Random(I);
    FUnits[I].Peer  := if I = 0 then -1 else Random(I);
    Write(I);
  end;
end;

{ One random edit; answers what it did. ASmall: one that leaves the set of units and types as it is, and the include file:
  after such edits a run must not resolve everything again. }
function TCorpus.Edit(ASmall: Boolean): string;
const
  SMALL = [edRenameMember, edRetype, edDropUses, edDropRoutine, edDropField];
  NAMES: array [TEdit] of string = ('unit', 'type name', 'member name', 'type of the value', 'used unit', 'routines', 'field', 'include file');
begin
  var Kind : TEdit  := TEdit(Random(Ord(High(TEdit)) + 1));
  var Index: Integer:= Random(UNIT_COUNT);
  if ASmall then
  begin
    while Kind not in SMALL do Kind:= TEdit(Random(Ord(High(TEdit)) + 1));
    while edDelete in FUnits[Index].Off do Index:= Random(UNIT_COUNT);
  end;
  if Kind = edInclude then
  begin
    FInclude:= not FInclude;
    WriteInclude;
    Exit(NAMES[Kind]);
  end;
  if (Kind <> edDelete) and (edDelete in FUnits[Index].Off) then Kind:= edDelete;
  if Kind in FUnits[Index].Off then
  begin
    Exclude(FUnits[Index].Off, Kind);
    Result:= 'back';
  end
  else
  begin
    Include(FUnits[Index].Off, Kind);
    Result:= 'away';
  end;
  Write(Index);
  Result:= Format('U%.2d %s %s', [Index, NAMES[Kind], Result]);
end;

function RoundId(const AName: string; ARound: Integer): string;
begin
  Result:= Format('edits-%s-%d', [AName, ARound]);
end;

procedure TDLTV300r1EditsTest.RunChain(AFx: TC4Fx; const AName, ALibrary: string; ASeed: Integer);
var
  Corpus: TCorpus;
begin
  var Folder: string:= AFx.P(AName);
  var Followed: string:= AFx.P(AName + '-followed.sqlite');
  var Fresh: string:= AFx.P(AName + '-fresh.sqlite');
  if ALibrary = '' then Corpus.Make(Folder, 'TObject', '', ASeed)
  else Corpus.Make(Folder, 'TLibGrid', 'Lib.Grid', ASeed);
  var LibraryDb: string:= if ALibrary = '' then 'none' else ALibrary;
  AFx.Run(['index', Folder, '--db', Followed, '--library-db', LibraryDb]);
  var Scoped: Integer:= 0;
  var Reasons: string:= '';
  var Differs: Boolean:= False;
  for var Round: Integer:= 1 to ROUNDS do
  begin
    var Done: string:= '';
    for var I: Integer:= 1 to EDITS do Done:= Done + Corpus.Edit(Odd(Round)) + '; ';  // dl:ok concat-in-loop@3e59 -- REVIEWED 2026-12-27 2.10 R1: a few edits a round, for the message
    var Said: string:= AFx.Run(['index', Folder, '--db', Followed, '--library-db', LibraryDb]).Out;
    if Said.Contains('SCOPED pass') then Inc(Scoped)
    else Reasons:= Reasons + #13#10 + TRegEx.Match(Said, 'whole database because [^\r\n]*').Value;  // dl:ok regex-created-in-loop@dfca -- REVIEWED 2026-12-27 2.10 R1: once a round, beside a whole index run
    { control: the index of the round before is not the index of this one. Edits can cancel each other, so more than one round. }
    if (Round > 1) and not Differs then Differs:= TH2.CompareDb(AFx.Work, Followed, Fresh).Code = 1;
    TH2.RemoveDb(Fresh);
    AFx.Run(['index', Folder, '--db', Fresh, '--library-db', LibraryDb]);
    var Diff: TH2Diff:= TH2.CompareDb(AFx.Work, Followed, Fresh);
    FRec.Add(RoundId(AName, Round), Diff.Same, Done + #13#10 + Diff.Text);
  end;
  FRec.Add('edits-' + AName + '-differs', Differs, 'two different trees compare as equal');
  FRec.Add('edits-' + AName + '-scoped', Scoped >= ROUNDS div 2, Format('%d of %d rounds resolved only a part', [Scoped, ROUNDS]) + Reasons);
end;

{ Two units declare TTwice, Use names it and uses neither. With one of the two gone the name has one meaning in the index.
  S.Order takes ByName itself, not its result; with the method renamed the call is bound to nothing and the name is no address. }
procedure TDLTV300r1EditsTest.CheckTwice(AFx: TC4Fx);
const
  FILLERS = 5;
  MESSAGE_LEN = 160;
  ORDER_TYPES = '  TLess = function(A: Integer): Integer;'#13#10'  TSorted = class'#13#10'    procedure Order(A: TLess);'#13#10'  end;'#13#10;
  ORDER_BODY  = 'procedure TSorted.Order(A: TLess);'#13#10'begin'#13#10'end;'#13#10;
begin
  var Folder: string:= AFx.P(TWICE);
  TDirectory.CreateDirectory(Folder);
  for var Name: string in ['One', 'Two'] do
    TFile.WriteAllText(TPath.Combine(Folder, Name + '.pas'), 'unit ' + Name + ';'#13#10'interface'#13#10'type'#13#10'  TTwice = class'#13#10 +
      '    procedure Go' + Name + ';'#13#10'  end;'#13#10 + (if Name = 'Two' then ORDER_TYPES else '') + 'implementation'#13#10'procedure TTwice.Go' + Name +
      ';'#13#10'begin'#13#10'end;'#13#10 + (if Name = 'Two' then ORDER_BODY else '') + 'end.'#13#10,
      TEncoding.ASCII);
  for var I: Integer:= 1 to FILLERS do
    TFile.WriteAllText(TPath.Combine(Folder, Format('Use%d.pas', [I])), Format('unit Use%d;', [I]) + #13#10'interface'#13#10'procedure Run;'#13#10 +
      'implementation'#13#10'var'#13#10'  G: TTwice;'#13#10'function ByName(A: Integer): Integer;'#13#10'begin'#13#10'  Result:= A;'#13#10'end;'#13#10'procedure Run;'#13#10'var'#13#10'  T: TTwice;'#13#10'  S: TSorted;'#13#10'begin'#13#10'  T:= G;'#13#10 +
      '  T.GoOne;'#13#10'  S.Order(ByName);'#13#10'  if ByName(1) = 1 then Exit;'#13#10'end;'#13#10'end.'#13#10, TEncoding.ASCII);
  var Second: string:= TPath.Combine(Folder, 'Two.pas');
  var Text: string:= TFile.ReadAllText(Second);
  for var Step: string in ['away', 'back', 'renamed'] do
  begin
    AFx.Run(['index', Folder, '--db', AFx.P('twice-followed.sqlite'), '--library-db', 'none']);
    if Step = 'away' then TFile.Delete(Second)
    else TFile.WriteAllText(Second, if Step = 'renamed' then Text.Replace('Order', 'Sorter') else Text, TEncoding.ASCII);
    var Said: string:= AFx.Run(['index', Folder, '--db', AFx.P('twice-followed.sqlite'), '--library-db', 'none']).Out;
    TH2.RemoveDb(AFx.P('twice-fresh.sqlite'));
    AFx.Run(['index', Folder, '--db', AFx.P('twice-fresh.sqlite'), '--library-db', 'none']);
    var Diff: TH2Diff:= TH2.CompareDb(AFx.Work, AFx.P('twice-followed.sqlite'), AFx.P('twice-fresh.sqlite'));
    FRec.Add(TWICE + '-' + Step, Diff.Same and Said.Contains('SCOPED pass'), Diff.Text + ' ' + Copy(Said, Pos('whole database', Said), MESSAGE_LEN));
  end;
end;

procedure TDLTV300r1EditsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v300r1edits');
  try
    Fx.CopyFixture('tests\dltester\areas\v300r1\fixtures\rtl', 'rtl');
    Fx.Run(['index', Fx.P('rtl'), '--db', Fx.P('rtl.sqlite'), '--deep']);
    RunChain(Fx, CHAIN_PLAIN, '', SEED_PLAIN);
    RunChain(Fx, CHAIN_LIB, Fx.P('rtl.sqlite'), SEED_LIB);
    CheckTwice(Fx);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV300r1EditsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV300r1EditsTest.V300r1EditsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function CheckIds: TArray<string>;
begin
  Result:= [TWICE + '-away', TWICE + '-back', TWICE + '-renamed'];
  for var Name: string in [CHAIN_PLAIN, CHAIN_LIB] do
  begin
    for var Round: Integer:= 1 to ROUNDS do Result:= Result + [RoundId(Name, Round)];
    Result:= Result + ['edits-' + Name + '-differs', 'edits-' + Name + '-scoped'];
  end;
end;

initialization
  TC4Registry.Add('V300r1EditsCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV300r1EditsTest);

end.
