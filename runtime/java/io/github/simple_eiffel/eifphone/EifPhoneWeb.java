package io.github.simple_eiffel.eifphone;

import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import android.view.View;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.io.RandomAccessFile;
import java.net.ConnectException;
import java.net.NoRouteToHostException;
import java.net.SocketTimeoutException;
import java.net.URL;
import java.net.UnknownHostException;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.KeyStore;
import java.security.cert.CertificateFactory;
import java.util.Collections;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

import javax.net.ssl.HttpsURLConnection;
import javax.net.ssl.SSLContext;
import javax.net.ssl.SSLException;
import javax.net.ssl.SSLSocketFactory;
import javax.net.ssl.TrustManagerFactory;

/**
 * Gets files over HTTPS and posts parts of files, on threads of its own. Never shown.
 * Apps use PHONE_WEB and never edit this. eifphone.toml needs internet = true.
 */
public class EifPhoneWeb extends View {
	/** Told once for each request: the server's status, or 0 and why there was none. */
	public interface OnWebListener {
		void onWeb(int request, int status, String detail);
	}

	private static final int THREADS = 4;
	private static final int CONNECT_MS = 15000;
	private static final int READ_MS = 30000;
	private static final long MOST_GOT = 64L * 1024 * 1024;
	private static final int MOST_SENT = 4 * 1024 * 1024;
	private static final int MOST_SAID = 16 * 1024;	// of a server's words after a send

	private final Handler main = new Handler(Looper.getMainLooper());
	private final ExecutorService threads = Executors.newFixedThreadPool(THREADS, work -> {
		Thread t = new Thread(work, "eifphone-web");
		t.setDaemon(true);
		return t;
	});
	private final Set<HttpsURLConnection> open = Collections.newSetFromMap(new ConcurrentHashMap<>());
	private final Map<String, String> only = new ConcurrentHashMap<>();	// host: its one certificate's file
	private final Map<String, String> named = new ConcurrentHashMap<>();	// host: whom its certificate must name
	private final Map<String, SSLSocketFactory> factories = new ConcurrentHashMap<>();	// by that file
	private volatile int era;	// raised by cancelAll: a request of an earlier one gives up
	private OnWebListener listener;

	public EifPhoneWeb(Context context) {
		super(context);
	}

	public void setOnWebListener(OnWebListener l) {
		listener = l;
	}

	/** `wire' is lines: verb, request, address, path, offset, count, then any headers. */
	public void ask(String wire) {
		final String[] f = wire.split("\n", -1);
		final int request = Integer.parseInt(f[1]);
		final int mine = era;
		threads.execute(() -> work(f, request, mine));
	}

	/** `wire' is a host, the file of the one certificate to take from it, and whom that must name. */
	public void trustOnly(String wire) {
		String[] f = wire.split("\n", 3);
		factories.remove(f[1]);
		String host = f[0].toLowerCase(Locale.ROOT);
		named.put(host, f.length > 2 ? f[2] : host);	// first: no moment with less checked
		only.put(host, f[1]);
	}

	/** Trusts the certificate in `path' alone; the host's name is still checked against it. */
	private SSLSocketFactory factoryFor(String path) throws Refusal {
		SSLSocketFactory known = factories.get(path);
		if (known != null) return known;
		try (InputStream in = new FileInputStream(path)) {
			KeyStore store = KeyStore.getInstance(KeyStore.getDefaultType());
			store.load(null, null);
			store.setCertificateEntry("only", CertificateFactory.getInstance("X.509").generateCertificate(in));
			TrustManagerFactory trust = TrustManagerFactory.getInstance(TrustManagerFactory.getDefaultAlgorithm());
			trust.init(store);
			SSLContext context = SSLContext.getInstance("TLS");
			context.init(null, trust.getTrustManagers(), null);
			known = context.getSocketFactory();
			factories.put(path, known);
			return known;
		} catch (IOException | GeneralSecurityException x) {
			throw new Refusal("secure");
		}
	}

	/** Give up on all that was asked before now. */
	public void cancelAll() {
		era++;
		for (HttpsURLConnection c : open) {
			threads.execute(c::disconnect);	// never on the drawing thread
		}
	}

	private void work(String[] f, int request, int mine) {
		HttpsURLConnection c = null;
		try {
			if (mine != era) throw new Refusal("canceled");
			if (!f[2].startsWith("https://")) throw new Refusal("address");
			if (f[3].isEmpty()) throw new Refusal("file");
			c = (HttpsURLConnection) new URL(f[2]).openConnection();
			String certificate = only.get(c.getURL().getHost().toLowerCase(Locale.ROOT));
			if (certificate != null) {
				c.setSSLSocketFactory(factoryFor(certificate));
				final String name = named.get(c.getURL().getHost().toLowerCase(Locale.ROOT));
				c.setHostnameVerifier((host, session) -> HttpsURLConnection.getDefaultHostnameVerifier().verify(name, session));
			}
			c.setConnectTimeout(CONNECT_MS);
			c.setReadTimeout(READ_MS);
			c.setInstanceFollowRedirects(false);
			c.setUseCaches(false);
			c.setRequestProperty("User-Agent", "eifphone");	// Android's own names the phone's model
			for (int i = 6; i < f.length; i++) {
				int colon = f[i].indexOf(':');
				if (colon < 1) throw new Refusal("header");
				try {
					c.setRequestProperty(f[i].substring(0, colon).trim(), f[i].substring(colon + 1).trim());
				} catch (IllegalArgumentException x) {
					throw new Refusal("header");
				}
			}
			open.add(c);
			if (mine != era) throw new Refusal("canceled");
			if (f[0].equals("get")) get(c, f, request, mine);
			else post(c, f, request, mine);
		} catch (Refusal x) {
			told(request, 0, x.getMessage());
		} catch (IOException | RuntimeException x) {
			told(request, 0, mine != era ? "canceled" : reason(x));
		} finally {
			if (c != null) open.remove(c);
		}
	}

	private void get(HttpsURLConnection c, String[] f, int request, int mine) throws IOException {
		int status = c.getResponseCode();
		if (status < 200 || status > 299) {
			c.disconnect();
			told(request, status, "");
			return;
		}
		File whole = new File(f[3]);
		File part = new File(f[3] + ".part" + request);
		long size = 0;
		try {
			try (InputStream in = c.getInputStream(); OutputStream out = opened(part)) {
				byte[] b = new byte[16384];
				for (int n = in.read(b); n >= 0; n = in.read(b)) {
					size += n;
					if (size > MOST_GOT) {
						c.disconnect();
						throw new Refusal("large");
					}
					if (mine != era) throw new Refusal("canceled");
					try {
						out.write(b, 0, n);
					} catch (IOException x) {
						throw new Refusal("file");
					}
				}
			}
			if (!part.renameTo(whole)) throw new Refusal("file");
		} finally {
			part.delete();	// gone already when it became the whole file
		}
		told(request, status, Long.toString(size));
	}

	private static OutputStream opened(File file) throws Refusal {
		try {
			return new FileOutputStream(file);
		} catch (IOException x) {
			throw new Refusal("file");
		}
	}

	private void post(HttpsURLConnection c, String[] f, int request, int mine) throws IOException {
		int count = Integer.parseInt(f[5]);
		if (count < 1 || count > MOST_SENT) throw new Refusal("large");
		byte[] body = new byte[count];
		try (RandomAccessFile file = new RandomAccessFile(f[3], "r")) {
			file.seek(Long.parseLong(f[4]));
			file.readFully(body);
		} catch (IOException x) {
			throw new Refusal("file");
		}
		c.setRequestMethod("POST");
		c.setDoOutput(true);
		if (c.getRequestProperty("Content-Type") == null) {
			c.setRequestProperty("Content-Type", "application/octet-stream");
		}
		c.setFixedLengthStreamingMode(count);
		try (OutputStream out = c.getOutputStream()) {
			out.write(body);
		}
		int status = c.getResponseCode();
		ByteArrayOutputStream said = new ByteArrayOutputStream();
		try (InputStream in = status > 399 ? c.getErrorStream() : c.getInputStream()) {
			byte[] b = new byte[4096];
			for (int n = in == null ? -1 : in.read(b); n >= 0 && said.size() < MOST_SAID; n = in.read(b)) {
				said.write(b, 0, Math.min(n, MOST_SAID - said.size()));
			}
		}
		if (mine != era) throw new Refusal("canceled");
		told(request, status, new String(said.toByteArray(), StandardCharsets.UTF_8));
	}

	private static String reason(Exception x) {
		if (x instanceof SocketTimeoutException) return "timeout";
		if (x instanceof UnknownHostException || x instanceof ConnectException || x instanceof NoRouteToHostException) return "offline";
		if (x instanceof SSLException) return "secure";
		return "error " + x.getClass().getSimpleName();
	}

	private void told(final int request, final int status, final String detail) {
		main.post(() -> {
			if (listener != null) listener.onWeb(request, status, detail);
		});
	}

	/** A request that ends here, with the word that says why. */
	private static final class Refusal extends IOException {
		Refusal(String why) {
			super(why);
		}
	}
}
