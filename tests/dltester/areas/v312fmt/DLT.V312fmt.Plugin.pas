unit DLT.V312fmt.Plugin;

{ Lane FMT312: the half of the RAD Studio command "Format This Method" that needs no IDE. The other half, the editor buffer and its undo,
  is seen only in the IDE. }

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The replacement in the editor buffer.</summary>
  [TestFixture]
  [Category('v312fmt')]
  TDLTV312MethodEditTest = class
  private
    FWork: string;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    /// <summary>With text outside ASCII before and inside the method the replacement gives what a write to the file gives.</summary>
    [Test] procedure SameAsAWrite;
    /// <summary>A refusal, no change and a broken answer are sentences, and no replacement.</summary>
    [Test] procedure NoEdit;
    /// <summary>An answer whose old text is not at its place in the buffer replaces nothing.</summary>
    [Test] procedure OtherBuffer;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir,
  DragLint.Plugin.MethodEdit;

const
  EOL = #13#10;
  SOURCE = 'unit U; // '#$0436#$20AC + EOL + 'implementation' + EOL + 'procedure A;' + EOL + 'begin' + EOL + 'if X=''' + #$0416 + ''' then Y := 1; { '#$00E9' }' + EOL + 'end;' +
    EOL + 'end.' + EOL;
  LINE_A = '5';

procedure TDLTV312MethodEditTest.Setup;
begin
  FWork:= TDLWorkDir.New('v312edit');
end;

procedure TDLTV312MethodEditTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function Bytes(const pText: string): TBytes;
begin
  Result:= TEncoding.UTF8.GetBytes(pText);
end;

procedure TDLTV312MethodEditTest.SameAsAWrite;
var
  Edit: TMethodEdit;
begin
  var FileName: string:= TPath.Combine(FWork, 'copy.pas');
  TFile.WriteAllBytes(FileName, CopyOfBuffer(Bytes(SOURCE)));
  var Args: TArray<string>:= ['format-method', '--in', FileName, '--line', LINE_A, '--no-ini', '--json', '--formatter', TDLPaths.Repo('third_party\yadf2\bin64\YADF2.exe')];
  var Run:= TDLEngine.Run(Args, FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.AreEqual('', MethodEditOf(Bytes(SOURCE), Run.StdOut, Edit));
  var Buffer: TBytes:= Bytes(SOURCE);
  var After: TBytes:= Copy(Buffer, 0, Edit.Start) + BytesOf(RawByteString(Edit.NewText)) + Copy(Buffer, Edit.Finish, Length(Buffer));
  Run:= TDLEngine.Run(Args + ['--apply'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.AreEqual(TFile.ReadAllText(FileName, TEncoding.UTF8), TEncoding.UTF8.GetString(After));
  Assert.AreNotEqual(SOURCE, TEncoding.UTF8.GetString(After), 'something was formatted');
end;

procedure TDLTV312MethodEditTest.NoEdit;
var
  Edit: TMethodEdit;
begin
  Assert.AreEqual('Not formatted. No method here.', MethodEditOf(Bytes(SOURCE), '{"result":"refused","message":"No method here."}', Edit));
  Assert.AreEqual('The method has this form already.', MethodEditOf(Bytes(SOURCE), '{"result":"same"}', Edit));
  Assert.Contains(MethodEditOf(Bytes(SOURCE), '', Edit), 'no answer that can be read');
  Assert.Contains(MethodEditOf(Bytes(SOURCE), 'Unknown argument', Edit), 'no answer that can be read');
end;

procedure TDLTV312MethodEditTest.OtherBuffer;
const
  ANSWER = '{"result":"change","start":3,"end":7,"before":"unit","after":"UNIT"}';
var
  Edit: TMethodEdit;
begin
  Assert.AreEqual('', MethodEditOf(Bytes(SOURCE), ANSWER, Edit), 'the same answer fits its own buffer');
  Assert.AreEqual(0, Edit.Start);
  Assert.Contains(MethodEditOf(Bytes('{ }' + SOURCE), ANSWER, Edit), 'not found at its place');
  Assert.Contains(MethodEditOf(Bytes('un'), ANSWER, Edit), 'not found at its place');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312MethodEditTest);

end.
