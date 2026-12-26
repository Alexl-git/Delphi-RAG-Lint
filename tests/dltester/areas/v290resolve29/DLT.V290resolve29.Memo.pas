unit DLT.V290resolve29.Memo;

/// <summary>2.9 RESOLVE29: a function that keeps its answers in a dictionary of its own object is "not proven", not
/// "writes its own fields", and so are its callers; a counter, a registration, a fill under another key and a second
/// written field keep the effect. Opening a file for reading is no global write; creating one is.</summary>
/// <remarks>A routine P.. has neither the own-field nor the global flag and is not proven either, a routine W.. keeps the
/// flag. Runner DLT.V260purityfileage26.PurityFixture; the second unit is indexed as the library. Both compile.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The memo and file-reading fixtures.</summary>
  [TestFixture]
  [Category('v290resolve29')]
  TDLTV290resolve29MemoTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture and reads the summaries once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One routine, one flag.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V290resolve29MemoCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.V260purityfileage26.PurityFixture;

const
  CT_LIB: TArray<string> = [
    'unit MiniLib;',
    'interface',
    'const',
    '  fmCreate = $FF00;',
    '  fmOpenRead = 0;',
    '  fmShareDenyWrite = $20;',
    'type',
    '  TDictionary<K, V> = class',
    '  private',
    '    FCount: Integer;',
    '    FKeys: TArray<K>;',
    '    FValues: TArray<V>;',
    '    function GetItem(const AKey: K): V;',
    '    procedure SetItem(const AKey: K; const AValue: V);',
    '  protected',
    '    function Same(const A, B: K): Boolean; virtual;',
    '  public',
    '    function TryGetValue(const AKey: K; var AValue: V): Boolean;',
    '    function ContainsKey(const AKey: K): Boolean;',
    '    procedure Add(const AKey: K; const AValue: V);',
    '    procedure AddOrSetValue(const AKey: K; const AValue: V);',
    '    procedure Clear;',
    '    property Count: Integer read FCount;',
    '    property Items[const AKey: K]: V read GetItem write SetItem; default;',
    '  end;',
    '  TFileStream = class',
    '  private',
    '    FHandle: THandle;',
    '  public',
    '    constructor Create(const AName: string; AMode: Word);',
    '  end;',
    '  TFile = class',
    '  private',
    '    class procedure InternalCheckFilePathParam(const APath: string);',
    '  public',
    '    class function Exists(const APath: string): Boolean;',
    '    class function ReadAllText(const APath: string): string;',
    '    class procedure WriteAllText(const APath, AText: string);',
    '  end;',
    'function FileCreate(const AName: string): THandle;',
    'function FileOpen(const AName: string; AMode: Word): THandle;',
    'function IntToStr(A: Integer): string;',
    'implementation',
    'var',
    '  GLastHandle: THandle;',
    'function IntToStr(A: Integer): string;',
    'begin',
    '  if A = 0 then Result:= ''0'' else Result:= ''1'';',
    'end;',
    'function FileCreate(const AName: string): THandle;',
    'begin',
    '  Inc(GLastHandle);',
    '  Result:= GLastHandle;',
    'end;',
    'function FileOpen(const AName: string; AMode: Word): THandle;',
    'begin',
    '  Result:= Length(AName) + AMode;',
    'end;',
    'function TDictionary<K, V>.Same(const A, B: K): Boolean;',
    'begin',
    '  Result:= False;',
    'end;',
    'function TDictionary<K, V>.TryGetValue(const AKey: K; var AValue: V): Boolean;',
    'begin',
    '  Result:= False;',
    '  for var I: Integer:= 0 to FCount - 1 do',
    '    if Same(FKeys[I], AKey) then',
    '    begin',
    '      AValue:= FValues[I];',
    '      Result:= True;',
    '    end;',
    'end;',
    'function TDictionary<K, V>.ContainsKey(const AKey: K): Boolean;',
    'begin',
    '  Result:= (FCount > 0) and Same(FKeys[0], AKey);',
    'end;',
    'procedure TDictionary<K, V>.Add(const AKey: K; const AValue: V);',
    'begin',
    '  FCount:= FCount + 1;',
    '  FKeys:= FKeys + [AKey];',
    '  FValues:= FValues + [AValue];',
    'end;',
    'procedure TDictionary<K, V>.AddOrSetValue(const AKey: K; const AValue: V);',
    'begin',
    '  Add(AKey, AValue);',
    'end;',
    'procedure TDictionary<K, V>.Clear;',
    'begin',
    '  FCount:= 0;',
    'end;',
    'function TDictionary<K, V>.GetItem(const AKey: K): V;',
    'begin',
    '  TryGetValue(AKey, Result);',
    'end;',
    'procedure TDictionary<K, V>.SetItem(const AKey: K; const AValue: V);',
    'begin',
    '  Add(AKey, AValue);',
    'end;',
    'constructor TFileStream.Create(const AName: string; AMode: Word);',
    'begin',
    '  if AMode = fmCreate then FHandle:= FileCreate(AName) else FHandle:= FileOpen(AName, AMode);',
    'end;',
    'class procedure TFile.InternalCheckFilePathParam(const APath: string);',
    'begin',
    '  if not TFile.Exists(APath) then raise TObject.Create;',
    'end;',
    'class function TFile.Exists(const APath: string): Boolean;',
    'begin',
    '  Result:= APath <> '''';',
    'end;',
    'class function TFile.ReadAllText(const APath: string): string;',
    'begin',
    '  InternalCheckFilePathParam(APath);',
    '  var S: TFileStream:= TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);',
    '  Result:= APath;',
    '  S.Free;',
    'end;',
    'class procedure TFile.WriteAllText(const APath, AText: string);',
    'begin',
    '  InternalCheckFilePathParam(APath);',
    '  TFileStream.Create(APath, fmCreate).Free;',
    'end;',
    'end.'];
  CT_MEMO: TArray<string> = [
    'unit Memo;',
    'interface',
    'uses MiniLib;',
    'type',
    '  TNames = class',
    '  private',
    '    FMap: TDictionary<Integer, string>;',
    '    FSeen: TDictionary<Integer, Boolean>;',
    '    FCount: TDictionary<Integer, Integer>;',
    '    function Look(AId: Integer): string;',
    '  public',
    '    function PExit(AId: Integer): string;',
    '    function PExitVar(AId: Integer): string;',
    '    function PBlock(AId: Integer): string;',
    '    function PIndex(AId: Integer): string;',
    '    function PSelf(AId: Integer): string;',
    '    function WSeen(AId: Integer): Boolean;',
    '    function WCount(AId: Integer): Integer;',
    '    function WKey(AId: Integer): string;',
    '    function WOther(AId: Integer): string;',
    '    function WAlso(AId: Integer): string;',
    '    function WProc(AId: Integer): Boolean;',
    '    function PText(AId: Integer): string;',
    '    function WText(AId: Integer): string;',
    '  end;',
    '  TUser = class',
    '  private',
    '    FNames: TNames;',
    '  public',
    '    function PCaller(AId: Integer): string;',
    '    function WCaller(AId: Integer): Boolean;',
    '  end;',
    'function PReadAll(const AName: string): string;',
    'procedure WWriteAll(const AName: string);',
    'function PStream(const AName: string): Boolean;',
    'function WStreamMode(const AName: string; AMode: Word): Boolean;',
    'procedure WStreamNew(const AName: string);',
    'implementation',
    'function TNames.Look(AId: Integer): string;',
    'begin',
    '  Result:= IntToStr(AId);',
    'end;',
    'function TNames.PExit(AId: Integer): string;',
    'begin',
    '  if FMap.TryGetValue(AId, Result) then Exit;',
    '  Result:= Look(AId);',
    '  FMap.Add(AId, Result);',
    'end;',
    'function TNames.PExitVar(AId: Integer): string;',
    'begin',
    '  var S: string;',
    '  if (FMap <> nil) and FMap.TryGetValue(AId, S) then Exit(S);',
    '  Result:= Look(AId);',
    '  if FMap.Count > 100 then FMap.Clear;',
    '  FMap.AddOrSetValue(AId, Result);',
    'end;',
    'function TNames.PBlock(AId: Integer): string;',
    'begin',
    '  if not FMap.TryGetValue(AId, Result) then',
    '  begin',
    '    Result:= Look(AId);',
    '    FMap.Add(AId, Result);',
    '  end;',
    'end;',
    'function TNames.PIndex(AId: Integer): string;',
    'begin',
    '  if FMap.TryGetValue(AId, Result) then Exit;',
    '  Result:= Look(AId);',
    '  FMap[AId]:= Result;',
    'end;',
    'function TNames.PSelf(AId: Integer): string;',
    'begin',
    '  if Self.FMap.TryGetValue(AId, Result) then Exit;',
    '  Result:= Look(AId);',
    '  Self.FMap.Add(AId, Result);',
    'end;',
    'function TNames.WSeen(AId: Integer): Boolean;',
    'begin',
    '  if FSeen.TryGetValue(AId, Result) then Exit(False);',
    '  Result:= True;',
    '  FSeen.Add(AId, Result);',
    'end;',
    'function TNames.WCount(AId: Integer): Integer;',
    'begin',
    '  if not FCount.TryGetValue(AId, Result) then Result:= 0;',
    '  Inc(Result);',
    '  FCount.AddOrSetValue(AId, Result);',
    'end;',
    'function TNames.WKey(AId: Integer): string;',
    'begin',
    '  if FMap.TryGetValue(AId, Result) then Exit;',
    '  Result:= Look(AId);',
    '  FMap.Add(AId + 1, Result);',
    'end;',
    'function TNames.WOther(AId: Integer): string;',
    'begin',
    '  if FMap.TryGetValue(AId, Result) then Exit;',
    '  FMap.Add(AId, ''seen'');',
    '  Result:= Look(AId);',
    'end;',
    'function TNames.WAlso(AId: Integer): string;',
    'begin',
    '  if FMap.TryGetValue(AId, Result) then Exit;',
    '  Result:= Look(AId);',
    '  FMap.Add(AId, Result);',
    '  FSeen.Add(AId, True);',
    'end;',
    'function TNames.WProc(AId: Integer): Boolean;',
    'begin',
    '  Result:= not FSeen.ContainsKey(AId);',
    '  if Result then FSeen.Add(AId, True);',
    'end;',
    'function TNames.PText(AId: Integer): string;',
    'begin',
    '  if FMap.TryGetValue(Length(''a'' + IntToStr(AId)), Result) then Exit;',
    '  Result:= Look(AId);',
    '  FMap.Add(Length(''a'' + IntToStr(AId)), Result);',
    'end;',
    'function TNames.WText(AId: Integer): string;',
    'begin',
    '  if FMap.TryGetValue(Length(''a'' + IntToStr(AId)), Result) then Exit;',
    '  Result:= Look(AId);',
    '  FMap.Add(Length(''bb'' + IntToStr(AId)), Result);',
    'end;',
    'function TUser.PCaller(AId: Integer): string;',
    'begin',
    '  Result:= FNames.PExit(AId);',
    'end;',
    'function TUser.WCaller(AId: Integer): Boolean;',
    'begin',
    '  Result:= FNames.WSeen(AId);',
    'end;',
    'function PReadAll(const AName: string): string;',
    'begin',
    '  Result:= TFile.ReadAllText(AName);',
    'end;',
    'procedure WWriteAll(const AName: string);',
    'begin',
    '  TFile.WriteAllText(AName, ''x'');',
    'end;',
    'function PStream(const AName: string): Boolean;',
    'begin',
    '  var S: TFileStream:= TFileStream.Create(AName, fmOpenRead or fmShareDenyWrite);',
    '  Result:= S <> nil;',
    '  S.Free;',
    'end;',
    'function WStreamMode(const AName: string; AMode: Word): Boolean;',
    'begin',
    '  var S: TFileStream:= TFileStream.Create(AName, AMode);',
    '  Result:= S <> nil;',
    '  S.Free;',
    'end;',
    'procedure WStreamNew(const AName: string);',
    'begin',
    '  TFileStream.Create(AName, fmCreate).Free;',
    'end;',
    'end.'];
  { no own-field write, no global write, and not effect-free }
  CT_MAYBE: TArray<string> = ['PExit', 'PExitVar', 'PBlock', 'PIndex', 'PSelf', 'PText', 'PCaller', 'PReadAll', 'PStream'];
  CT_FIELD: TArray<string> = ['WSeen', 'WCount', 'WKey', 'WOther', 'WAlso', 'WProc', 'WText', 'WCaller'];
  CT_GLOBAL: TArray<string> = ['WWriteAll', 'WStreamMode', 'WStreamNew'];

function Fixture: TPurityFixture;
begin
  Result:= Default(TPurityFixture);
  Result.Area:= 'v290resolve29m';
  Result.UnitName:= 'Memo';
  Result.Source:= CT_MEMO;
  Result.LibSource:= CT_LIB;
  for var N: string in CT_MAYBE do
    Result.Sums:= Result.Sums + [['no_field_' + LowerCase(N), N, '-s'], ['no_global_' + LowerCase(N), N, '-g'],
      ['not_proven_' + LowerCase(N), N, '+?']];
  for var N: string in CT_FIELD do Result.Sums:= Result.Sums + [['field_' + LowerCase(N), N, '+s']];
  for var N: string in CT_GLOBAL do Result.Sums:= Result.Sums + [['global_' + LowerCase(N), N, '+g']];
end;

procedure TDLTV290resolve29MemoTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  RunPurityFixture(FRec, Fixture);
end;

procedure TDLTV290resolve29MemoTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV290resolve29MemoTest.V290resolve29MemoCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V290resolve29MemoCheck', PurityFixtureIds(Fixture));
  TDUnitX.RegisterTestFixture(TDLTV290resolve29MemoTest);

end.
