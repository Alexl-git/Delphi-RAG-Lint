unit DLT.V311guiconv.Clip;

/// <summary>The clipboard of the window station of the test: text and copied files.</summary>
/// <remarks>Only for a station of its own: on the desktop of a user it is his clipboard. The window that owns the clipboard while it is written is
/// destroyed at once, because the next program that empties it would send that window a message and wait for a thread that does not pump.</remarks>

interface

type
  /// <summary>Reads and writes the clipboard.</summary>
  TGuiClip = class
  strict private
    class procedure Put(pFormat: Cardinal; const pData; pSize: NativeUInt); static;
  public
    /// <summary>Replaces the content with a text.</summary>
    /// <param name="pText">The text.</param>
    /// <exception cref="EOSError">Another program holds the clipboard.</exception>
    class procedure SetText(const pText: string); static;
    /// <summary>Replaces the content with one copied file, as Explorer copies it.</summary>
    /// <param name="pPath">The file.</param>
    /// <exception cref="EOSError">Another program holds the clipboard.</exception>
    class procedure SetFile(const pPath: string); static;
    /// <summary>The text in it.</summary>
    /// <returns>'' when there is none or it cannot be opened.</returns>
    class function Text: string; static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.ShlObj,
  System.SysUtils;

const
  TRIES = 50;
  RETRY_MS = 100;

function Opened(pOwner: HWND): Boolean;
begin
  for var I: Integer:= 1 to TRIES do
  begin
    if OpenClipboard(pOwner) then Exit(True);
    Sleep(RETRY_MS);
  end;
  Result:= False;
end;

class procedure TGuiClip.Put(pFormat: Cardinal; const pData; pSize: NativeUInt);
begin
  { without an owner window SetClipboardData fails after EmptyClipboard }
  var Owner: HWND:= CreateWindowEx(0, 'STATIC', nil, 0, 0, 0, 0, 0, 0, 0, HInstance, nil);
  Win32Check(Owner <> 0);
  try
    if not Opened(Owner) then RaiseLastOSError;
    try
      EmptyClipboard;
      var Mem: HGLOBAL:= GlobalAlloc(GMEM_MOVEABLE, pSize);
      Win32Check(Mem <> 0);
      Move(pData, GlobalLock(Mem)^, pSize);
      GlobalUnlock(Mem);
      Win32Check(SetClipboardData(pFormat, Mem) <> 0);
    finally
      CloseClipboard;
    end;
  finally
    DestroyWindow(Owner);
  end;
end;

class procedure TGuiClip.SetText(const pText: string);
begin
  Put(CF_UNICODETEXT, PChar(pText)^, (Length(pText) + 1) * SizeOf(Char));
end;

class procedure TGuiClip.SetFile(const pPath: string);
begin
  var Names: string:= pPath + #0#0;
  var Buf: TBytes;
  SetLength(Buf, SizeOf(TDropFiles) + Length(Names) * SizeOf(Char));
  var Head: PDropFiles:= PDropFiles(@Buf[0]);
  Head.pFiles:= SizeOf(TDropFiles);
  Head.fWide:= True;
  Move(PChar(Names)^, Buf[SizeOf(TDropFiles)], Length(Names) * SizeOf(Char));
  Put(CF_HDROP, Buf[0], Length(Buf));
end;

class function TGuiClip.Text: string;
begin
  Result:= '';
  if not Opened(0) then Exit;
  try
    var Mem: THandle:= GetClipboardData(CF_UNICODETEXT);
    if Mem = 0 then Exit;
    Result:= PChar(GlobalLock(Mem));
    GlobalUnlock(Mem);
  finally
    CloseClipboard;
  end;
end;

end.