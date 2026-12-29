unit DLT.V312d5path.Common;

/// <summary>The fixture of the area: a program Old.dpr in the folder p that uses U1, and a U1.pas in ..\b and one in ..\c.</summary>
/// <remarks>Everything is written to a folder of the test and indexed into old.sqlite there. Not thread-safe.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>Base of the fixtures: writes the program, runs the engine.</summary>
  TOldProgramTest = class
  strict private
    FTemp: string;
    FHome: string;
  strict protected
    /// <summary>A path in the folder of the test.</summary>
    /// <param name="pName">Relative; '' = the folder itself.</param>
    /// <returns>The full path.</returns>
    function Path(const pName: string): string;
    /// <summary>Writes a file.</summary>
    /// <param name="pName">Relative path.</param>
    /// <param name="pText">The text; | stands for a new line.</param>
    procedure Write(const pName, pText: string);
    /// <summary>Runs the engine.</summary>
    /// <param name="pArgs">The arguments.</param>
    /// <returns>Both outputs, stdout first.</returns>
    function Run(const pArgs: TArray<string>): string;
    /// <summary>index --project on the program, without a library; must end with 0.</summary>
    /// <param name="pProject">The project file in the folder p.</param>
    /// <returns>The output.</returns>
    function Index(const pProject: string = 'Old.dpr'): string;
    /// <summary>True when the index has a symbol of this name.</summary>
    /// <param name="pName">The name.</param>
    /// <returns>Whether it is there.</returns>
    function Holds(const pName: string): Boolean;
  public
    /// <summary>Writes the program and the two units.</summary>
    [Setup] procedure Setup; virtual;
    /// <summary>Deletes the folder.</summary>
    [TearDown] procedure TearDown;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Paths,
  DLT.Temp;

const
  { U1 with one routine that is always there and two behind a define }
  UNIT_TEXT = 'unit U1;|interface|procedure Say%0:s;|{$IFDEF ONE}|procedure SayOne;|{$ENDIF}|{$IFDEF TWO}|procedure SayTwo;|{$ENDIF}|implementation|' +
    'procedure Say%0:s; begin end;|{$IFDEF ONE}|procedure SayOne; begin end;|{$ENDIF}|{$IFDEF TWO}|procedure SayTwo; begin end;|{$ENDIF}|end.';

function TOldProgramTest.Path(const pName: string): string;
begin
  Result:= if pName = '' then FTemp else TPath.Combine(FTemp, pName);
end;

procedure TOldProgramTest.Write(const pName, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFilePath(Path(pName)));
  TFile.WriteAllText(Path(pName), pText.Replace('|', #13#10) + #13#10, TEncoding.ASCII);
end;

function TOldProgramTest.Run(const pArgs: TArray<string>): string;
begin
  var Answer:= TDLEngine.Run(pArgs, FTemp);
  Result:= Answer.StdOut + Answer.StdErr;
end;

function TOldProgramTest.Index(const pProject: string): string;
begin
  var Answer:= TDLEngine.Run(['index', '--project', Path('p\' + pProject), '--db', Path('old.sqlite'), '--library-db', 'none'], FTemp);
  Result:= Answer.StdOut + Answer.StdErr;
  Assert.AreEqual(0, Answer.ExitCode, Result);
end;

function TOldProgramTest.Holds(const pName: string): Boolean;
begin
  var Answer:= TDLEngine.Run(['sql', '--db', Path('old.sqlite'), '--query', Format('SELECT ''n='' || COUNT(*) AS N FROM symbols WHERE name = ''%s''', [pName])], FTemp);
  Assert.AreEqual(0, Answer.ExitCode, Answer.StdOut + Answer.StdErr);
  Assert.Contains(Answer.StdOut, 'n=');
  Result:= not Answer.StdOut.Contains('n=0');
end;

procedure TOldProgramTest.Setup;
begin
  FTemp:= TDLTemp.NewTestDir('v312d5path', 'OldProgram');
  FHome:= TDLEngine.EngineHome;
  TDLEngine.SetEngineHome(TDLPaths.EngineExe);
  Write('p\Old.dpr', 'program Old;|uses U1;|begin|end.');
  Write('b\U1.pas', Format(UNIT_TEXT, ['B']));
  Write('c\U1.pas', Format(UNIT_TEXT, ['C']));
end;

procedure TOldProgramTest.TearDown;
begin
  TDLEngine.SetEngineHome(FHome);
  if TDirectory.Exists(FTemp) then TDirectory.Delete(FTemp, True);
end;

end.