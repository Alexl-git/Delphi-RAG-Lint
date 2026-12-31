unit uOrderDeskProtocol;

{ What client and server agree on beside the row classes: address, actions and status codes.
  A request is POST /<TABLE>/<action> with one row, written by WriteTo, as its body. Who sends it and the lock on the row are headers. }

interface

const
  /// <summary>The server listens on this computer only: it asks nobody for a password.</summary>
  SERVER_ADDRESS = '127.0.0.1';
  /// <summary>The port of the server.</summary>
  SERVER_PORT = 8087;
  /// <summary>Reads the row whose key columns the request has.</summary>
  ACTION_LOAD = 'load';
  /// <summary>Inserts the row or updates the one with the same key.</summary>
  ACTION_SAVE = 'save';
  /// <summary>Reads the row and locks it for the user, until save-exit or release, or 15 minutes after the last sign of life.</summary>
  ACTION_EDIT = 'edit';
  /// <summary>Starts the 15 minutes again.</summary>
  ACTION_RENEW = 'renew';
  /// <summary>Saves the row and ends the lock.</summary>
  ACTION_SAVE_EXIT = 'save-exit';
  /// <summary>Ends the lock without saving.</summary>
  ACTION_RELEASE = 'release';
  /// <summary>Header with the name of the user, encoded as in a URL.</summary>
  HEADER_USER = 'X-User';
  /// <summary>Header with the lock: the answer to edit has it, each later request about the row sends it back.</summary>
  HEADER_LOCK = 'X-Lock';
  /// <summary>A row in the stream form of the generated classes.</summary>
  MIME_ROW = 'application/octet-stream';
  /// <summary>Done; the body of the answer is the row.</summary>
  HTTP_OK = 200;
  /// <summary>Not a request this server knows, or a damaged row; the body says why.</summary>
  HTTP_BAD_REQUEST = 400;
  /// <summary>No row has this key.</summary>
  HTTP_NOT_FOUND = 404;
  /// <summary>Another user has the row, or your lock is lost; nothing was saved. The body says who or why.</summary>
  HTTP_CONFLICT = 409;
  /// <summary>The database refused; the body says why.</summary>
  HTTP_FAILED = 500;

implementation

end.
