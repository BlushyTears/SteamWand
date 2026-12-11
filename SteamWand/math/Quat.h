#pragma once

// Personal quaternion notes (Might get mostly deleted at some point, and so might this entire lib in favour of DirectXMath.h that is more optimized for this):
// Source: https://lisyarus.github.io/blog/posts/introduction-to-quaternions.html#section-associativity

// Summary: A quaternion is just a 4-dimensional vector representing a rotation in space
// Quaternions are associative with itself and scalars
// Quaternions are generally not commutative
// Addition and subtraction works component-wise

// notation in complex form: a + bi + cj + dk = (a, b, c, d)
// We rely on the latter to simplify multiplication, but when 
// we want to compute a quaternion we need to rely on the former for computing

// multiplying two quaternions: (a, b, c, d) * (w, x, y, z) =
// ( aw - bx - cy - dz )
// ( ax + bw + cz - dy )
// ( ay - bz + cw + dx )
// ( az + by - cx + dw )

// In complex form, this would look like this (I = (1, 0, 0, 0) aka 1:

// aw * I^2 + bx * i^2 + cy * j^2 + dz * k^2 + 
// ax * Ii + bw * iI + cz * jk + dy * kj + 
// ay * Ij + bz * ik + cw * jI + dx * ki +
// az * Ik + by * iJ + cx * ji + dw * kI

// Since I = 1, we can also rule out many of these above operations from 16 to 7
// I^2= I
// I * i = i * I = i
// I * j = j * I = j
// I * k = k * I = k

// From here we can also settle out that some of these above quaternions behave like real numbers, such as
// a = (a, 0, 0, 0) aka their product is just the product of the coefficients:
// (a, 0, 0, 0) * (b, 0, 0, 0) = (aI) * (bI) = ab * I^2 = ab * I = (ab, 0, 0, 0)
// And multiplying such a quaternion by an arbitrary quaternion is the same as multiplying it with a number a:

// From now on we shall drop I and just write: a + bi + cj + dk

// And now we are left with 9 basis quaternion multiplications for all possible combinations of i,j and k.
// This is basically the imaginary part of each quaternion:
// i^2 = j^2 = k^2 = - 1
// ij = -ji = k
// jk = -kj = i
// ki = -ik = j

// And if we insert those rules into our original formula we now have 16 operations again:

// (a + bi + cj + dx) * (w + xi + yj + zk)
//	 ( aw - bx - cy - dz )
// + ( ax + bw + cz - dy )i
// + ( ay - bz + cw + dx )j
// + ( az + by - cx + dw )k

// Given a quaternion q = a + xi + yj + zk, the 'a' is the "scalar" part of the quaternion;
// The 'u' x,y,z is the vec3 part of the quaternion;
// and i,j,k correspond to 3d vector axes (1, 0, 0), (0, 1, 0) and (0, 0, 1)
// This way, we can represent a quaternion as (a, u) of a real number and a 3d vector (alternatively a + u)

#include <algorithm>
#include <cmath>
#include <numbers>

#include "Vec3.h"
#include "Vec4.h"
#include "Mat4.h"

struct Quaternion
{
	float x = 0.0f;
	float y = 0.0f;
	float z = 0.0f;
	float w = 1.0f;
};

// Hamilton product to concatenate two quaternions
inline Quaternion operator*(const Quaternion& p, const Quaternion& q)
{
	// Todo, i want operator overloading for all these reeeeeeee
	Quaternion res;
	res.x = p.w * q.x + p.x * q.w + p.y * q.z - p.z * q.y;
	res.y = p.w * q.y - p.x * q.z + p.y * q.w + p.z * q.x;
	res.z = p.w * q.z + p.x * q.y - p.y * q.x + p.z * q.w;
	res.w = p.w * q.w - p.x * q.x - p.y * q.y - p.z * q.z;
	return res;
}

// Rotate arbitrary vector by quaternion, to give us a newly rotated vector!
// Todo: update operator overloading in vec3 class to be better suited for these things
inline vec3 operator*(const Quaternion& q, const vec3& v)
{
	// t = 2 * cross(q.xyz, v)
	float tx = 2.0f * (q.y * v.z - q.z * v.y);
	float ty = 2.0f * (q.z * v.x - q.x * v.z);
	float tz = 2.0f * (q.x * v.y - q.y * v.x);

	// res = v + q.w * t + cross(q.xyz, t)
	vec3 res;
	res.x = v.x + q.w * tx + (q.y * tz - q.z * ty);
	res.y = v.y + q.w * ty + (q.z * tx - q.x * tz);
	res.z = v.z + q.w * tz + (q.x * ty - q.y * tx);
	return res;
}

inline mat4 operator*(const Quaternion& q, const mat4& mat)
{
	vec3 x = { mat[0].x, mat[0].y, mat[0].z };
	vec3 y = { mat[1].x, mat[1].y, mat[1].z };
	vec3 z = { mat[2].x, mat[2].y, mat[2].z };
	vec3 w = { mat[0].w, mat[1].w, mat[2].w };

	vec3 newX = q * x;
	vec3 newY = q * y;
	vec3 newZ = q * z;
	vec3 newW = q * w;

	mat4 new_mat =
	{
		{newX.x, newX.y, newX.z, newW.x},
		{newY.x, newY.y, newY.z, newW.y},
		{newZ.x, newZ.y, newZ.z, newW.z},
		{mat[3].x, mat[3].y, mat[3].z, mat[3].w},
	};

	return new_mat;
}

// Create a quaternion given some vec3 axis
// maybe this should be one of few constructors
inline Quaternion CreateQuaternion(const vec3& axis, float angle)
{
	vec3 unitAxis = normalize(axis);
	float halfAngle = angle * 0.5f;
	float s = std::sin(halfAngle);

	Quaternion q;
	q.x = unitAxis.x * s;
	q.y = unitAxis.y * s;
	q.z = unitAxis.z * s;
	q.w = std::cos(halfAngle);
	return q;
}

// Reference: https://www.euclideanspace.com/maths/geometry/rotations/conversions/matrixToQuaternion/
inline Quaternion Matrix2Quaternion(const mat4& m)
{
	Quaternion q;
	float tr = m[0][0] + m[1][1] + m[2][2];

	if (tr > 0.0f)
	{
		float S = std::sqrt(tr + 1.0f) * 2.0f; // S = 4 * qw
		q.w = 0.25f * S;
		q.x = (m[2][1] - m[1][2]) / S;
		q.y = (m[0][2] - m[2][0]) / S;
		q.z = (m[1][0] - m[0][1]) / S;
	}
	else if ((m[0][0] > m[1][1]) && (m[0][0] > m[2][2]))
	{
		float S = std::sqrt(1.0f + m[0][0] - m[1][1] - m[2][2]) * 2.0f; // S = 4 * qx
		q.w = (m[2][1] - m[1][2]) / S;
		q.x = 0.25f * S;
		q.y = (m[0][1] + m[1][0]) / S;
		q.z = (m[0][2] + m[2][0]) / S;
	}
	else if (m[1][1] > m[2][2])
	{
		float S = std::sqrt(1.0f + m[1][1] - m[0][0] - m[2][2]) * 2.0f; // S = 4 * qy
		q.w = (m[0][2] - m[2][0]) / S;
		q.x = (m[0][1] + m[1][0]) / S;
		q.y = 0.25f * S;
		q.z = (m[1][2] + m[2][1]) / S;
	}
	else
	{
		float S = std::sqrt(1.0f + m[2][2] - m[0][0] - m[1][1]) * 2.0f; // S = 4 * qz
		q.w = (m[1][0] - m[0][1]) / S;
		q.x = (m[0][2] + m[2][0]) / S;
		q.y = (m[1][2] + m[2][1]) / S;
		q.z = 0.25f * S;
	}

	return q;
}

// Returns normalized quaternion
// Maybe this should be moved to mat4.h
inline mat4 Quaternion2Matrix(const Quaternion& q)
{
	Quaternion q_norm = Normalize(q);

	float xx = q_norm.x * q_norm.x;
	float yy = q_norm.y * q_norm.y;
	float zz = q_norm.z * q_norm.z;
	float xy = q_norm.x * q_norm.y;
	float xz = q_norm.x * q_norm.z;
	float yz = q_norm.y * q_norm.z;
	float wx = q_norm.w * q_norm.x;
	float wy = q_norm.w * q_norm.y;
	float wz = q_norm.w * q_norm.z;

	// Row-major layout (each vec4 is one horizontal row)
	mat4 R =
	{
		vec4{ 1.0f - 2.0f * (yy + zz), 2.0f * (xy - wz), 2.0f * (xz + wy), 0.0f },
		vec4{ 2.0f * (xy + wz), 1.0f - 2.0f * (xx + zz),  2.0f * (yz - wx), 0.0f },
		vec4{ 2.0f * (xz - wy), 2.0f * (yz + wx), 1.0f - 2.0f * (xx + yy), 0.0f },
		vec4{ 0.0f, 0.0f, 0.0f, 1.0f }
	};

	return R;
}

// a is real number
// u is the 3d vector
// 
// q* = a - u = a - xi - yj - zk
// aka negate the vector part of the quaternion
inline Quaternion GetConjugate(const Quaternion& p)
{
	Quaternion q;

	q.x = p.x * -1;
	q.y = p.y * -1;
	q.z = p.z * -1;
	q.w = p.w;

	return q;
}

inline float GetLengthSquared(const Quaternion& p)
{
	return p.x * p.x + p.y * p.y + p.z * p.z + p.w * p.w;
}

inline float GetLength(const Quaternion& p)
{
	return std::sqrt(GetLengthSquared(p));
}

inline Quaternion GetInverse(const Quaternion& p)
{
	Quaternion q = GetConjugate(p);

	float len = pow(GetLength(p), 2);
	// avoid divide by 0
	if (len == 0)
		len = 0.001f;

	q.x /= len;
	q.y /= len;
	q.z /= len;
	q.w /= len;

	return q;
}

// (pq* + qp*) cancels out the imaginary parts so it's just normal dot product
inline float DotProduct(const Quaternion& p, const Quaternion& q)
{
	return p.x * q.x + p.y * q.y + p.z * q.z + p.w * q.w;
}

inline Quaternion Normalize(const Quaternion& p)
{
	float len = GetLength(p);
	
	if (len == 0.0f)
		return Quaternion{ 0.0f, 0.0f, 0.0f, 1.0f };

	float invLen = 1.0f / len;
	return Quaternion{
		p.x * invLen,
		p.y * invLen,
		p.z * invLen,
		p.w * invLen
	};
}

// Rotate vector by using a unit quaternion
inline vec3 RotateVector(const Quaternion& p, const vec3 v)
{
	return p * v;
}

inline Quaternion Slerp(const Quaternion& a, const Quaternion& b, float t)
{
	t = std::clamp(t, 0.0f, 1.0f);
	float dot = DotProduct(a, b);
	Quaternion target = b;

	if (dot < 0.0f)
	{
		target = GetConjugate(target);
		target.w *= -1;
		dot = -dot;
	}

	// Normalized & standard lerp if dot product is bigger than DOT_THRESHHOLD
	const float DOT_THRESHHOLD = 0.9995f;
	if (dot > DOT_THRESHHOLD)
	{
		Quaternion res{
			a.x + (target.x - a.x) * t,
			a.y + (target.y - a.y) * t,
			a.z + (target.z - a.z) * t,
			a.w + (target.w - a.w) * t,
		};
		return Normalize(res);
	}

	// Standard slerp formula
	dot = std::clamp(dot, -1.0f, 1.0f);
	float theta = std::acos(dot);
	float sinTheta = std::sin(theta);

	float weightA = std::sin((1.0f - t) * theta) / sinTheta;
	float weightB = std::sin(t * theta) / sinTheta;

	return Quaternion{
		weightA * a.x + weightB * b.x,
		weightA * a.y + weightB * b.y,
		weightA * a.z + weightB * b.z,
		weightA * a.w + weightB * b.w,
	};
}