package funkin.backend.system.macros;

#if macro
import sys.io.Process;
#end

class GitCommitMacro {
	/**
	 * Returns the official commit number
	 */
	public static var commitNumber(get, never):Int;
	/**
	 * Returns the official commit hash
	 */
	public static var commitHash(get, never):String;
	/**
	 * Returns the official commit hash in long format
	 */
	public static var commitHashLong(get, never):String;
	/**
	 * Returns the official commit message
	 */
	public static var commitMessage(get, never):String;
	/**
	 * Returns the official commit author
	 */
	public static var commitAuthor(get, never):String;
	/**
	 * Returns the official commit date + time
	**/
	public static var commitDate(get, never):Date;
	/**
	 * Returns the branch name
	**/
	public static var currentBranch(get, never):String;
	/**
	 * Returns if there are uncommitted changes
	**/
	public static var hasUncommittedChanges(get, never):Bool;

	// GETTERS
	#if REGION
	private static inline function get_commitNumber()
		return __getCommitNumber();

	private static inline function get_commitHash()
		return __getCommitHash();
	private static inline function get_commitHashLong()
		return __getCommitHashLong();

	private static inline function get_commitMessage()
		return __getCommitMessage();
	private static inline function get_commitAuthor()
		return __getCommitAuthor();
	private static inline function get_commitDate()
		return __getCommitDate();

	private static inline function get_currentBranch()
		return __getCurrentBranch();
	private static inline function get_hasUncommittedChanges()
		return __getHasUncommittedChanges();
	#end

	// INTERNAL MACROS
	#if REGION
	private static macro function __getCommitHash() {
		#if display
		return macro $v{"-"};
		#else
		var v:String = officialInfo().hash;
		return macro $v{v};
		#end
	}

	private static macro function __getCommitNumber() {
		#if display
		return macro $v{0};
		#else
		var v:Int = officialInfo().number;
		return macro $v{v};
		#end
	}

	private static macro function __getCommitHashLong() {
		#if display
		return macro $v{"-"};
		#else
		var v:String = officialInfo().hashLong;
		return macro $v{v};
		#end
	}

	private static macro function __getCommitMessage() {
		#if display
		return macro $v{"-"};
		#else
		var v:String = officialInfo().message;
		return macro $v{v};
		#end
	}

	private static macro function __getCommitAuthor() {
		#if display
		return macro $v{"-"};
		#else
		var v:String = officialInfo().author;
		return macro $v{v};
		#end
	}

	private static macro function __getCommitDate() {
		#if display
		return macro $v{Date.now()};
		#else
		var v:String = officialInfo().date;
		return macro Date.fromString($v{v});
		#end
	}

	private static macro function __getCurrentBranch() {
		#if display
		return macro $v{"-"};
		#else
		return macro $v{"main"};
		#end
	}

	private static macro function __getHasUncommittedChanges() {
		#if display
		return macro $v{false};
		#else
		try {
			var process = new Process("git", ["status", "--porcelain"], false);
			if (process.exitCode() != 0)
				throw 'Could not fetch current branch';

			return macro $v{process.stdout.readLine().toString() != ""};
		} catch(e) {}
		return macro $v{false}
		#end
	}
	#end

	#if macro
	static var _info:Dynamic = null;

	/**
	 * 1) try the official repository through the GitHub API
	 * 2) if that fails (no curl / no network / rate limited) fall back to the
	 *    commit the project is currently built from
	 */
	static function officialInfo():Dynamic {
		if (_info != null)
			return _info;

		var info = fetchFromGitHub();
		if (info == null)
			info = fetchFromLocalGit();

		if (info == null)
			info = {
				number: 0,
				hash: "-",
				hashLong: "-",
				message: "-",
				author: "-",
				date: "1970-01-01T00:00:00"
			};

		_info = info;
		return _info;
	}

	/**
	 * `curl -D -` prints the response headers too, and the commit count lives in
	 * `Link: <https://api.github.com/...&page=3639>; rel="last"`.
	 */
	static function fetchFromGitHub():Dynamic {
		try {
			var proc = new Process("curl", [
				"-s", "-m", "20", "-D", "-",
				"https://api.github.com/repos/CodenameCrew/CodenameEngine/commits?per_page=1"
			]);
			var out = proc.stdout.readAll().toString();
			proc.exitCode(true);

			var sep = out.indexOf("\r\n\r\n");
			if (sep < 0) sep = out.indexOf("\n\n");
			if (sep < 0) return null;

			var headers = out.substr(0, sep).toLowerCase();
			var body = StringTools.trim(out.substr(sep + 2));
			if (body.length == 0 || body.charAt(0) != "[") return null;

			var arr:Dynamic = haxe.Json.parse(body);
			if (arr == null || arr.length == null || arr.length == 0) return null;

			var count = 0;
			var re = ~/page=(\d+)>;\s*rel="last"/;
			if (re.match(headers)) count = Std.parseInt(re.matched(1));
			if (count <= 0) return null;

			var c:Dynamic = arr[0];
			var sha:String = c.sha;
			var date:String = c.commit.committer.date;
			if (StringTools.endsWith(date, "Z")) date = date.substr(0, date.length - 1);

			return {
				number: count,
				hash: sha.substr(0, 7),
				hashLong: sha,
				message: c.commit.message.split("\n")[0],
				author: c.commit.author.name,
				date: date
			};
		} catch(e:Dynamic) {}

		return null;
	}

	/**
	 * Fallback: the commit the project is currently built from.
	 */
	static function fetchFromLocalGit():Dynamic {
		try {
			var cnt = new Process("git", ["rev-list", "HEAD", "--count"], false);
			cnt.exitCode(true);
			var number = Std.parseInt(StringTools.trim(cnt.stdout.readLine()));

			var sh = new Process("git", ["rev-parse", "--short", "HEAD"], false);
			sh.exitCode(true);
			var hash = StringTools.trim(sh.stdout.readLine());

			var lng = new Process("git", ["rev-parse", "HEAD"], false);
			lng.exitCode(true);
			var hashLong = StringTools.trim(lng.stdout.readLine());

			var msg = new Process("git", ["log", "-1", "--pretty=%s"], false);
			msg.exitCode(true);
			var message = StringTools.trim(msg.stdout.readLine());

			var au = new Process("git", ["log", "-1", "--pretty=%an"], false);
			au.exitCode(true);
			var author = StringTools.trim(au.stdout.readLine());

			var oldTz = Sys.getEnv("TZ");
			Sys.putEnv("TZ", "UTC0");
			var dt = new Process("git", ["log", "-1", "--date=format-local:%Y-%m-%dT%H:%M:%S", "--pretty=%cd"], false);
			dt.exitCode(true);
			Sys.putEnv("TZ", oldTz);
			var date = StringTools.trim(dt.stdout.readLine());

			return {
				number: number,
				hash: hash,
				hashLong: hashLong,
				message: message,
				author: author,
				date: date
			};
		} catch(e:Dynamic) {}

		return null;
	}
	#end
}
