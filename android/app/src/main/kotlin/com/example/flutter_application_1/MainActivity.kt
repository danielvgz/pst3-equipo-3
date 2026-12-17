package com.example.flutter_application_1

import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyInfo
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyFactory
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.Signature
import java.security.spec.ECGenParameterSpec
import java.security.MessageDigest
import java.util.concurrent.Executor

class MainActivity : FlutterFragmentActivity() {
    private val channelName = "rrhh/device_security"
    private val keyAlias = "rrhh_attendance_signing_key_v1"
    private lateinit var mainExecutor: Executor

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        mainExecutor = ContextCompat.getMainExecutor(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isBiometricAvailable" -> result.success(
                        BiometricManager.from(this).canAuthenticate(
                            BiometricManager.Authenticators.BIOMETRIC_STRONG
                        ) == BiometricManager.BIOMETRIC_SUCCESS
                    )
                    "enrollDevice" -> authenticate(
                        title = "Enrolar este teléfono",
                        subtitle = "Confirme con huella o rostro para proteger su clave",
                        signature = null,
                        onSuccess = {
                            try {
                                result.success(publicKeyResponse(createOrLoadKey()))
                            } catch (error: Exception) {
                                result.error("key_enrollment_failed", error.message, null)
                            }
                        },
                        onError = { code, message -> result.error(code, message, null) }
                    )
                    "getPublicKey" -> try {
                        val publicKey = loadPublicKey()
                        if (publicKey != null && !isHardwareBacked()) {
                            throw IllegalStateException("La clave no está protegida por hardware.")
                        }
                        result.success(publicKey?.let(::publicKeyResponse))
                    } catch (error: Exception) {
                        result.error("key_read_failed", error.message, null)
                    }
                    "signPayload" -> {
                        val payload = call.argument<String>("payload")
                        if (payload.isNullOrBlank()) {
                            result.error("invalid_payload", "No se recibió el contenido de la marcación.", null)
                        } else {
                            try {
                                val privateKey = loadPrivateKey()
                                val signer = Signature.getInstance("SHA256withECDSA")
                                signer.initSign(privateKey)
                                authenticate(
                                    title = "Confirmar marcación",
                                    subtitle = "Autorice la firma con huella o rostro",
                                    signature = signer,
                                    onSuccess = { authenticatedSigner ->
                                        try {
                                            val verifiedSigner = authenticatedSigner
                                                ?: throw IllegalStateException("La biometría no autorizó la firma.")
                                            verifiedSigner.update(payload.toByteArray(Charsets.UTF_8))
                                            result.success(
                                                mapOf(
                                                    "signature" to Base64.encodeToString(
                                                        verifiedSigner.sign(),
                                                        Base64.NO_WRAP
                                                    ),
                                                    "publicKey" to Base64.encodeToString(
                                                        loadPublicKey()!!.encoded,
                                                        Base64.NO_WRAP
                                                    )
                                                )
                                            )
                                        } catch (error: Exception) {
                                            result.error("signing_failed", error.message, null)
                                        }
                                    },
                                    onError = { code, message -> result.error(code, message, null) }
                                )
                            } catch (error: Exception) {
                                result.error("key_unavailable", error.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun authenticate(
        title: String,
        subtitle: String,
        signature: Signature?,
        onSuccess: (Signature?) -> Unit,
        onError: (String, String) -> Unit
    ) {
        val availability = BiometricManager.from(this).canAuthenticate(
            BiometricManager.Authenticators.BIOMETRIC_STRONG
        )
        if (availability != BiometricManager.BIOMETRIC_SUCCESS) {
            onError("biometric_unavailable", "Configure huella o rostro fuerte en el teléfono.")
            return
        }

        val prompt = BiometricPrompt(
            this,
            mainExecutor,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(
                    authenticationResult: BiometricPrompt.AuthenticationResult
                ) {
                    onSuccess(authenticationResult.cryptoObject?.signature)
                }

                override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                    onError("biometric_cancelled", errString.toString())
                }

                override fun onAuthenticationFailed() {
                    // Keep the system prompt open so the user can retry or cancel.
                }
            }
        )
        val promptInfo = BiometricPrompt.PromptInfo.Builder()
            .setTitle(title)
            .setSubtitle(subtitle)
            .setNegativeButtonText("Cancelar")
            .setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_STRONG)
            .build()

        if (signature == null) {
            prompt.authenticate(promptInfo)
        } else {
            prompt.authenticate(promptInfo, BiometricPrompt.CryptoObject(signature))
        }
    }

    private fun createOrLoadKey(): java.security.PublicKey {
        val existingKey = loadPublicKey()
        if (existingKey != null) {
            if (!isHardwareBacked()) {
                throw IllegalStateException("La clave existente no está protegida por hardware.")
            }
            return existingKey
        }

        val generator = KeyPairGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_EC,
            "AndroidKeyStore"
        )
        val spec = KeyGenParameterSpec.Builder(
            keyAlias,
            KeyProperties.PURPOSE_SIGN
        )
            .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
            .setDigests(KeyProperties.DIGEST_SHA256)
            .setUserAuthenticationRequired(true)
            .setInvalidatedByBiometricEnrollment(true)
            .apply {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    setUserAuthenticationParameters(
                        0,
                        KeyProperties.AUTH_BIOMETRIC_STRONG
                    )
                } else {
                    setUserAuthenticationValidityDurationSeconds(-1)
                }
            }
            .build()
        generator.initialize(spec)
        val publicKey = generator.generateKeyPair().public

        if (!isHardwareBacked()) {
            KeyStore.getInstance("AndroidKeyStore").apply {
                load(null)
                deleteEntry(keyAlias)
            }
            throw IllegalStateException("El teléfono no ofrece un Keystore respaldado por hardware.")
        }
        return publicKey
    }

    private fun loadPublicKey(): java.security.PublicKey? {
        val store = KeyStore.getInstance("AndroidKeyStore")
        store.load(null)
        return store.getCertificate(keyAlias)?.publicKey
    }

    private fun loadPrivateKey(): java.security.PrivateKey {
        val store = KeyStore.getInstance("AndroidKeyStore")
        store.load(null)
        val privateKey = store.getKey(keyAlias, null) as? java.security.PrivateKey
            ?: throw IllegalStateException("Enrole este teléfono antes de marcar.")
        if (!isHardwareBacked()) {
            throw IllegalStateException("La clave no está protegida por hardware.")
        }
        return privateKey
    }

    private fun isHardwareBacked(): Boolean {
        val store = KeyStore.getInstance("AndroidKeyStore")
        store.load(null)
        val privateKey = store.getKey(keyAlias, null) as? java.security.PrivateKey ?: return false
        val factory = KeyFactory.getInstance(privateKey.algorithm, "AndroidKeyStore")
        val keyInfo = factory.getKeySpec(privateKey, KeyInfo::class.java)
        return keyInfo.isInsideSecureHardware
    }

    private fun publicKeyResponse(publicKey: java.security.PublicKey): Map<String, String> {
        val encoded = publicKey.encoded
        val fingerprint = MessageDigest.getInstance("SHA-256")
            .digest(encoded)
            .joinToString(":") { byte -> "%02X".format(byte) }
        return mapOf(
            "publicKey" to Base64.encodeToString(encoded, Base64.NO_WRAP),
            "fingerprint" to fingerprint
        )
    }
}
