unit DLT.T4e4.PpPlatformBuiltinsGuard;

/// <summary>Twin of run_pp_platform_builtins_guard.ps1 (lane ext-plat): `pp-profile --platform P` prints the engine built-in define set of each Delphi 13 target platform; per platform every must-have symbol is present and every must-not-have absent, Win32 / Win64 equal the dcc probe sets exactly, and an unknown platform gets the Win64 default set.</summary>
/// <remarks>One test per runner Check (the runner builds its ids from the case table: "P has S", "P lacks S", "P EXACT = compiler output", plus the unknown-platform check); the ids come from the same tables in this unit, so a table row is a test id the day it is added. The engine is a SPAWNED engine (TT3.Go) and `pp-profile` prints the set only; it compiles nothing (the dcc probe that produced the EXACT sets ran once, 2026-10-28). Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_pp_platform_builtins_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4PpPlatformBuiltinsGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1PpPlatformBuiltinsGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.T4e4.Common,
  System.Classes;


type
  /// <summary>One platform of the runner's case table.</summary>
  TPlat = record
    Name: string;
    Has: string;
    Lacks: string;
  end;

const
  COMMON = 'unicode,conditionalexpressions,ver370,nativecode,dcc,weakref';
  PLATS: array[0..9] of TPlat = (
    (Name: 'Win32'; Has: 'mswindows,win32,cpux86,cpu386,cpu32bits,assembler,underscoreimportname'; Lacks: 'win64,posix,cpu64bits,cpux64,compiler_version_37'),
    (Name: 'Win64'; Has: 'mswindows,win64,cpu64bits,cpux64,assembler'; Lacks: 'win32,posix,linux,cpux86_64,compiler_version_37'),
    (Name: 'Win64x'; Has: 'mswindows,win64,cpu64bits,cpux64'; Lacks: 'win32,posix,linux'),
    (Name: 'Linux64'; Has: 'linux,linux64,posix,posix64,cpux64,cpu64bits,externallinker'; Lacks: 'mswindows,win64,macos,android'),
    (Name: 'OSX64'; Has: 'macos,macos64,osx,osx64,posix,posix64,cpux64,cpu64bits'; Lacks: 'mswindows,linux,ios,cpuarm64'),
    (Name: 'OSXARM64'; Has: 'macos,macos64,osx,osx64,posix,posix64,cpuarm,cpuarm64,cpu64bits'; Lacks: 'mswindows,linux,ios,cpux64'),
    (Name: 'Android'; Has: 'android,android32,posix,posix32,cpuarm,cpuarm32,cpu32bits'; Lacks: 'mswindows,android64,linux,cpu64bits'),
    (Name: 'Android64'; Has: 'android,android64,posix,posix64,cpuarm,cpuarm64,cpu64bits'; Lacks: 'mswindows,android32,linux,cpu32bits'),
    (Name: 'iOSDevice64'; Has: 'ios,ios64,iosdevice,iosdevice64,macos,posix,posix64,cpuarm,cpuarm64,cpu64bits'; Lacks: 'mswindows,iossimulator,android'),
    (Name: 'iOSSimARM64'; Has: 'ios,ios64,iossimulator,macos,posix,posix64,cpuarm,cpuarm64,cpu64bits'; Lacks: 'mswindows,iosdevice,android'));
  EXACT_WIN32 = 'assembler,conditionalexpressions,cpu32bits,cpu386,cpux86,dcc,mswindows,nativecode,underscoreimportname,unicode,ver370,weakref,win32';
  EXACT_WIN64 = 'assembler,conditionalexpressions,cpu64bits,cpux64,dcc,mswindows,nativecode,unicode,ver370,weakref,win64';
  ID_UNKNOWN = 'unknown platform = Win64 default set';

/// <summary>The runner's Get-Set: every output line, trimmed and lower-cased, that is a bare identifier.</summary>
function GetSet(pFx: TC4Fx; const pPlat: string): TArray<string>;
begin
  Result:= nil;
  for var Ln: string in TT4.Both(pFx, ['pp-profile', '--platform', pPlat]).Replace(#13, '').Split([#10]) do
  begin
    var T: string:= Ln.Trim.ToLowerInvariant;
    if TRegEx.IsMatch(T, '^[a-z_][a-z0-9_]*$') then
      Result:= Result + [T];
  end;
end;

/// <summary>The sorted symbols joined with commas (Sort-Object, ordinal on lower-case ASCII).</summary>
function SortedJoin(const pSet: TArray<string>): string;
begin
  var L: TStringList:= TStringList.Create;
  try
    L.CaseSensitive:= True;
    for var S: string in pSet do
      L.Add(S);
    L.Sort;
    L.Delimiter:= ',';
    L.StrictDelimiter:= True;
    Result:= L.DelimitedText;
  finally
    L.Free;
  end;
end;

function ExactId(const pPlat: string): string;
begin
  Result:= pPlat + ' EXACT = compiler output';
end;

procedure TDLT4e4PpPlatformBuiltinsGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4ppplatformbuiltinsguard');
  try
    for var P: TPlat in PLATS do
    begin
      var SetOf: TArray<string>:= GetSet(Fx, P.Name);
      for var S: string in (P.Has + ',' + COMMON).Split([',']) do
        FRec.Add(P.Name + ' has ' + S, TT4.Has(SetOf, S), P.Name + ' (' + IntToStr(Length(SetOf)) + ' symbols)');
      for var S: string in P.Lacks.Split([',']) do
        FRec.Add(P.Name + ' lacks ' + S, not TT4.Has(SetOf, S), P.Name + ' (' + IntToStr(Length(SetOf)) + ' symbols)');
    end;
    var Got32: string:= SortedJoin(GetSet(Fx, 'Win32'));
    FRec.Add(ExactId('Win32'), Got32 = EXACT_WIN32, Got32);
    var Got64: string:= SortedJoin(GetSet(Fx, 'Win64'));
    FRec.Add(ExactId('Win64'), Got64 = EXACT_WIN64, Got64);
    var Unk: TArray<string>:= GetSet(Fx, 'NoSuchPlatform');
    var W64: TArray<string>:= GetSet(Fx, 'Win64');
    FRec.Add(ID_UNKNOWN, (string.Join(',', Unk) = string.Join(',', W64)) and (Length(Unk) > 0), string.Join(',', Unk));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4PpPlatformBuiltinsGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4PpPlatformBuiltinsGuardTest.T1PpPlatformBuiltinsGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var P: TPlat in PLATS do
  begin
    for var S: string in (P.Has + ',' + COMMON).Split([',']) do
      Result:= Result + [P.Name + ' has ' + S];
    for var S: string in P.Lacks.Split([',']) do
      Result:= Result + [P.Name + ' lacks ' + S];
  end;
  Result:= Result + [ExactId('Win32'), ExactId('Win64'), ID_UNKNOWN];
end;

initialization
  TC4Registry.Add('T1PpPlatformBuiltinsGuardCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4PpPlatformBuiltinsGuardTest);

end.