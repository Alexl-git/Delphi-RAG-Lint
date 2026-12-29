unit DragLint.Plugin.MethodEdit;

{ drag-lint 2.12, lane FMT312: turns the answer of `format-method --json` into one replacement in the editor buffer. No ToolsAPI, so the test
  project can use it. The engine reads a copy of the buffer: a byte order mark and then the bytes of the buffer, which the IDE hands out as
  UTF-8 whatever the file on disk has. }

interface

uses
  System.SysUtils;

type
  /// <summary>One replacement in an editor buffer, in bytes from its begin.</summary>
  TMethodEdit = record
    /// <summary>The first byte of the method.</summary>
    Start: Integer;
    /// <summary>The byte behind its last end.</summary>
    Finish: Integer;
    /// <summary>The formatted method, UTF-8.</summary>
    NewText: UTF8String;
  end;

/// <summary>The bytes of the copy that the engine reads.</summary>
/// <param name="pBuffer">The bytes of the editor buffer.</param>
/// <returns>A byte order mark and the buffer, so that the encoding is never guessed.</returns>
function CopyOfBuffer(const pBuffer: TBytes): TBytes;

/// <summary>Reads an answer of <c>format-method --json</c> about that copy.</summary>
/// <param name="pBuffer">The bytes of the editor buffer, as they were sent.</param>
/// <param name="pAnswer">What the engine printed.</param>
/// <param name="pEdit">The replacement; valid when the result is ''.</param>
/// <returns>'' when there is something to replace, otherwise a sentence for the user.</returns>
/// <remarks>The old text in the answer has to stand at its place in the buffer; else nothing is replaced.</remarks>
function MethodEditOf(const pBuffer: TBytes; const pAnswer: string; out pEdit: TMethodEdit): string;

implementation

uses
  System.JSON;

const
  RESULT_CHANGE = 'change';
  RESULT_SAME = 'same';
  UNREADABLE = 'The engine gave no answer that can be read. Nothing was changed.';

function CopyOfBuffer(const pBuffer: TBytes): TBytes;
begin
  Result:= TEncoding.UTF8.GetPreamble + pBuffer;
end;

function MethodEditOf(const pBuffer: TBytes; const pAnswer: string; out pEdit: TMethodEdit): string;
begin
  pEdit:= Default(TMethodEdit);
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(pAnswer);
  try
    var Kind: string:= if Root = nil then '' else Root.GetValue<string>('result', '');
    if Kind = '' then Exit(UNREADABLE);
    if Kind = RESULT_SAME then Exit('The method has this form already.');
    if Kind <> RESULT_CHANGE then Exit('Not formatted. ' + Root.GetValue<string>('message', ''));
    var Mark: Integer:= Length(TEncoding.UTF8.GetPreamble);
    pEdit.Start:= Root.GetValue<Integer>('start', -1) - Mark;
    pEdit.Finish:= Root.GetValue<Integer>('end', -1) - Mark;
    pEdit.NewText:= UTF8String(Root.GetValue<string>('after', ''));
    var Old: TBytes:= TEncoding.UTF8.GetBytes(Root.GetValue<string>('before', ''));
    if (pEdit.Start < 0) or (Old = nil) or (pEdit.Finish - pEdit.Start <> Length(Old)) or (pEdit.Finish > Length(pBuffer))
      or not CompareMem(@pBuffer[pEdit.Start], @Old[0], Length(Old)) then
      Exit('The method was not found at its place in the editor. Nothing was changed.');
    Result:= '';
  finally
    Root.Free;
  end;
end;

end.
